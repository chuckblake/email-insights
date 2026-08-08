---
title: "Hierarchy (Project / Task)"
description: "Adjacency-list recipe for parent/child work items — status enum, position, due dates, assignee, counter caches, kanban-ready"
category: pattern
status: PATTERN   # GENERATOR-candidate
applies_to: [hierarchy, projects, tasks, tree, adjacency-list, kanban, subtasks]
last_updated: 2026-07-19
---

# Hierarchy (Project / Task)

The recurring "container + items + subitems" shape: Project has Tasks, Tasks have subtasks, tasks have status/position/due date/assignee. Plain adjacency list (`parent_id`) — no tree gem until deep queries actually appear. The index comes out kanban-ready.

**GENERATOR-candidate:** this shape recurs enough that it should become a generator — but per the extract-from-working-code rule ([README.md](README.md)), only after it's been built by hand from this recipe in a real app. Build it, correct this doc, then extract.

## When to use / when not to

- **Use when:** work-item domains — projects/tasks, courses/lessons, campaigns/steps. Rename the models to your domain; keep the shape.
- **Don't use when:** the "hierarchy" is really a category label (use an enum or a `belongs_to :category`), or items never nest (skip `parent_id` entirely — delete it from the sketch, don't leave it dormant).
- **Related decision:** ADR 0009 (open) — tasks scope through project to account; don't denormalize `account_id` onto tasks without need.

## Data model

```ruby
create_table :projects do |t|
  t.references :account, null: false, foreign_key: true
  t.references :created_by_user, null: false, foreign_key: { to_table: :users }
  t.string  :name, null: false
  t.integer :status, null: false, default: 0
  t.integer :tasks_count, null: false, default: 0    # counter cache
  t.timestamps
end
add_index :projects, [:account_id, :status]

create_table :tasks do |t|
  t.references :project, null: false, foreign_key: true
  t.references :parent, foreign_key: { to_table: :tasks }        # adjacency list; nil = top-level
  t.references :assignee, foreign_key: { to_table: :users }
  t.references :created_by_user, null: false, foreign_key: { to_table: :users }
  t.string  :title, null: false
  t.integer :status, null: false, default: 0
  t.integer :position, null: false, default: 0
  t.date    :due_on
  t.integer :subtasks_count, null: false, default: 0   # counter cache
  t.timestamps
end
add_index :tasks, [:project_id, :status, :position]   # the kanban query
add_index :tasks, [:assignee_id, :status]
add_index :tasks, :due_on
```

```ruby
class Project < ApplicationRecord
  include Searchable, Filterable, Sortable
  belongs_to :account
  belongs_to :created_by_user, class_name: "User"
  has_many :tasks, dependent: :destroy

  enum :status, { active: 0, archived: 1 }, prefix: true
  # Badges: active → green, archived → gray
  validates :name, presence: true

  searchable_by :name
  filterable_by status: :enum, created_at: :date_range
  sortable_by :name, :created_at, default: { column: :created_at, direction: :desc }
end

class Task < ApplicationRecord
  belongs_to :project, counter_cache: true
  belongs_to :parent, class_name: "Task", optional: true, counter_cache: :subtasks_count
  belongs_to :assignee, class_name: "User", optional: true
  belongs_to :created_by_user, class_name: "User"
  has_many :subtasks, class_name: "Task", foreign_key: :parent_id, dependent: :destroy

  enum :status, { todo: 0, in_progress: 1, done: 2 }
  # Badges: todo → gray, in_progress → blue, done → green
  validates :title, presence: true
  validate :parent_belongs_to_same_project, if: :parent_id?

  scope :top_level, -> { where(parent_id: nil) }
  scope :board,     -> { top_level.order(:status, :position) }
end
```

**closure_tree note:** add `closure_tree` (or a recursive CTE) **only if** deep-tree queries appear — "all descendants at any depth", "full ancestor chain" as hot paths. One or two levels of subtasks need nothing beyond `parent_id`; the gem adds a hierarchy table and callbacks you'll pay for on every write.

## Dependencies

- **Gems:** none. (Position is a hand-rolled integer — `acts_as_list` only if reordering logic grows past one method.)
- **Kernel features assumed:** Account tenancy, concern trio, admin/app shared table partials, Kaminari.

## Bonding

- **Tenancy:** projects carry `account_id`; tasks trace through project. Look up tasks as `current_user.account.projects.find(...).tasks` — never `Task.find` bare.
- **Authorization:** cross-account project/task access is 404 (scoped queries); specs prove it.
- **Audit events (pending):** will emit `task.completed`, `project.archived` when the audit-log pattern lands.
- **Jobs:** none required by the base shape. Due-date reminders, if added, go in `config/recurring.yml` + a job following the idiom.
- **UI slots:** projects index (filters + empty state via concern trio), project show (task board grouped by status ordered by position — kanban-ready), task `_form`, nav entry.

## Steps

1. Migrations above (`db/migrate/`), renamed to your domain nouns.
2. Models above with the enums, validations, counter caches, and concern declarations.
3. Non-CRUD verbs as service objects: `Tasks::Complete` (sets status, will emit the audit event, enqueues side effects), `Tasks::Reorder` (position updates in a transaction).
4. Controllers + routes: `resources :projects do resources :tasks end`; a `PATCH reorder` member route on tasks hitting `Tasks::Reorder`.
5. Views: projects index via `_resource_index` idiom; project show renders the board (`tasks.board` grouped by status); shared task `_form` (title, status, assignee select scoped to the account, due_on, parent select of same-project tasks).
6. Nav entry for Projects.
7. Fixtures: two projects in different accounts (for scoping specs), tasks with a subtask.
8. Tests below; update this doc with what the build teaches (same PR) — that correction pass is what earns the GENERATOR promotion.

## Tests

- Model specs: validations, `parent_belongs_to_same_project`, counter caches increment/decrement, `board` ordering.
- Request specs: project + task CRUD happy paths; cross-account access 404; reorder endpoint.
- System spec: create project → add task → complete it, seeing the status badge change.

## Gotchas

1. **Validate parent is in the same project** — cross-project reparenting via crafted params corrupts every board query.
2. Counter caches don't fire on bulk operations (`update_all`, `import`) — `reset_counters` after any bulk path.
3. `dependent: :destroy` on `subtasks` recurses per row; fine for shallow trees, revisit if trees get deep (same trigger as closure_tree).
4. Keep `position` scoped per `(project, status)` column — global positions make cross-column kanban drags miscount.
5. Assignee select must be scoped to the account's users, not `User.all`.

## Related patterns

- [filtering-and-sorting.md](filtering-and-sorting.md) — the index page idiom
- [modals-and-slideouts.md](modals-and-slideouts.md) — task detail/edit in a slideout works well on boards
- `docs/conventions/data_layer/activerecord_patterns.md`, `state_records.md` (if "who closed this?" matters, status becomes a state record)
