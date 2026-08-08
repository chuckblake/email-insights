# frozen_string_literal: true

# App-standard form builder for public-surface forms (settings, auth, payments).
#
# Additive only: it adds NEW helpers on top of ActionView::Helpers::FormBuilder
# and never overrides built-ins (text_field, select, submit, ...), so every
# existing form renders byte-identical with or without it. It is installed as
# the default builder in ApplicationController — new forms get these helpers
# for free; existing forms migrate opportunistically.
#
# Markup and Tailwind classes are derived from the hand-written settings forms
# (app/views/settings/general/show.html.erb), so converted forms keep the
# current styling. Admin forms keep the BEM `.admin-form` pattern — see
# docs/conventions/frontend/forms.md.
#
#   <%= form_with model: @user, url: settings_general_path, method: :patch do |f| %>
#     <%= f.labeled_field :first_name, placeholder: "First name" %>
#     <%= f.labeled_field :email_address, as: :email_field, hint: "We never share this." %>
#     <%= f.labeled_select :role, User.roles.keys.map { |r| [r.humanize, r] } %>
#     <%= f.submit_button "Save changes" %>
#   <% end %>
class AppFormBuilder < ActionView::Helpers::FormBuilder
  LABEL_CLASSES = "block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
  FIELD_CLASSES = "w-full rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 " \
                  "px-3 py-2 text-gray-900 dark:text-white placeholder-gray-400 " \
                  "focus:border-primary focus:ring-1 focus:ring-primary"
  ERROR_FIELD_CLASSES = "border-red-400 dark:border-red-500"
  HINT_CLASSES = "mt-2 text-xs text-gray-500 dark:text-gray-400"
  ERROR_CLASSES = "mt-1 text-sm text-red-700 dark:text-red-400"
  SUBMIT_CLASSES = "px-4 py-2 bg-primary text-primary-foreground rounded-lg font-medium " \
                   "hover:bg-primary/90 focus:outline-none focus:ring-2 focus:ring-primary " \
                   "focus:ring-offset-2 transition-colors cursor-pointer"

  # Label + field + inline validation errors + optional hint.
  #
  #   <%= f.labeled_field :first_name, placeholder: "First name" %>
  #   <%= f.labeled_field :password, as: :password_field, hint: "At least 8 characters." %>
  def labeled_field(attribute, as: :text_field, label: nil, hint: nil, **options)
    field_wrapper(attribute, label: label, hint: hint) do
      public_send(as, attribute, **field_options(attribute, options))
    end
  end

  # Label + select + inline validation errors + optional hint. `options` takes
  # select options (prompt:, selected:, ...); other keywords become HTML options.
  #
  #   <%= f.labeled_select :country, country_choices, options: { prompt: "Select..." } %>
  def labeled_select(attribute, choices, label: nil, hint: nil, options: {}, **html_options)
    field_wrapper(attribute, label: label, hint: hint) do
      select(attribute, choices, options, field_options(attribute, html_options))
    end
  end

  # App-standard primary submit button.
  #
  #   <%= f.submit_button "Save changes" %>
  def submit_button(value = nil, **options)
    css = @template.class_names(SUBMIT_CLASSES, options.delete(:class))
    submit(value, **options.merge(class: css))
  end

  private

  def field_wrapper(attribute, label:, hint:)
    label_text = label # avoid shadowing FormBuilder#label below
    @template.tag.div do
      @template.safe_join([
        label(attribute, label_text, class: LABEL_CLASSES),
        yield,
        inline_errors(attribute),
        hint_text(hint)
      ].compact)
    end
  end

  def field_options(attribute, options)
    css = @template.class_names(FIELD_CLASSES, options[:class], errors_on?(attribute) ? ERROR_FIELD_CLASSES : nil)
    options.merge(class: css)
  end

  def inline_errors(attribute)
    return unless errors_on?(attribute)

    @template.tag.p(object.errors.full_messages_for(attribute).to_sentence, class: ERROR_CLASSES)
  end

  def hint_text(hint)
    return if hint.blank?

    @template.tag.p(hint, class: HINT_CLASSES)
  end

  def errors_on?(attribute)
    object.respond_to?(:errors) && object.errors.include?(attribute)
  end
end
