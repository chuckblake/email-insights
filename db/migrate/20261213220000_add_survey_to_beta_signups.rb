# frozen_string_literal: true

class AddSurveyToBetaSignups < ActiveRecord::Migration[8.2]
  def change
    %i[role_key monthly_time_key product_key role_other workaround_other product_other].each do |column|
      add_column :beta_signups, column, :string, if_not_exists: true
    end
    add_column :beta_signups, :workaround_keys, :string, array: true, default: [], if_not_exists: true
    add_column :beta_signups, :frustration, :text, if_not_exists: true
    add_column :beta_signups, :survey_completed_at, :datetime, if_not_exists: true
    add_column :beta_signups, :conversation_opt_in, :boolean, if_not_exists: true
  end
end
