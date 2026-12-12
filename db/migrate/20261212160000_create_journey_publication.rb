# frozen_string_literal: true

class CreateJourneyPublication < ActiveRecord::Migration[8.2]
  def change
    create_table :journey_reports do |t|
      t.references :account, null: false, foreign_key: true
      t.string :brand, null: false
      t.string :slug, null: false
      t.date :week_of, null: false
      t.string :status, null: false, default: "collecting"
      t.jsonb :edition, null: false, default: {}
      t.datetime :published_at
      t.timestamps
      t.index :slug, unique: true
      t.index :week_of, unique: true, where: "status <> 'withdrawn' OR published_at IS NOT NULL"
    end

    create_table :journey_profiles do |t|
      t.references :journey_report, null: false, foreign_key: true
      t.string :label, null: false
      t.string :address_digest, null: false
      t.timestamps
      t.index :address_digest, unique: true
      t.index [:journey_report_id, :label], unique: true
    end

    create_table :journey_events do |t|
      t.references :journey_profile, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :subject, null: false
      t.text :body, null: false, default: ""
      t.text :clean_html
      t.datetime :occurred_at, null: false
      t.string :delivery_digest
      t.timestamps
      t.index :delivery_digest, unique: true
    end

    create_table :journey_frames do |t|
      t.references :journey_event, null: false, foreign_key: true, index: { unique: true }
      t.binary :screenshot, null: false
      t.binary :thumbnail, null: false
      t.timestamps
    end
  end
end
