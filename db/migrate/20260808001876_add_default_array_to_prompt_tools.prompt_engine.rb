# This migration comes from prompt_engine (originally 20251105172202)
class AddDefaultArrayToPromptTools < ActiveRecord::Migration[8.0]
  def change
    change_column_default :prompt_engine_prompts, :tools, from: nil, to: []
    change_column_default :prompt_engine_prompt_versions, :tools, from: nil, to: []
  end
end
