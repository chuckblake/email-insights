# frozen_string_literal: true

require "rails_helper"

# == Schema Information
#
# Table name: app_demo_ai_responses
# Database name: primary
#
#  id            :bigint           not null, primary key
#  duration_ms   :integer
#  error_message :text
#  method_name   :string           not null
#  model         :string
#  prompt_label  :string
#  prompt_text   :text             not null
#  response_text :text
#  status        :string           default("pending")
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#
RSpec.describe AppDemo::AiResponse, type: :model do
  describe "validations" do
    it "requires method_name" do
      response = AppDemo::AiResponse.new(method_name: nil, prompt_text: "hello")
      expect(response).not_to be_valid
      expect(response.errors[:method_name]).to include("can't be blank")
    end

    it "requires prompt_text" do
      response = AppDemo::AiResponse.new(method_name: "simple_ask", prompt_text: nil)
      expect(response).not_to be_valid
      expect(response.errors[:prompt_text]).to include("can't be blank")
    end

    it "validates method_name inclusion" do
      response = AppDemo::AiResponse.new(method_name: "bogus", prompt_text: "hello")
      expect(response).not_to be_valid
      expect(response.errors[:method_name]).to include(/is not included/)
    end

    it "validates status inclusion" do
      response = AppDemo::AiResponse.new(
        method_name: "simple_ask",
        prompt_text: "hello",
        status: "bogus"
      )
      expect(response).not_to be_valid
    end

    it "accepts valid method names" do
      %w[simple_ask prompt_object prompt_engine].each do |method|
        response = AppDemo::AiResponse.new(method_name: method, prompt_text: "hello", status: "pending")
        expect(response).to be_valid
      end
    end
  end

  describe "status helpers" do
    it "#completed?" do
      response = AppDemo::AiResponse.new(status: "completed")
      expect(response).to be_completed
    end

    it "#failed?" do
      response = AppDemo::AiResponse.new(status: "failed")
      expect(response).to be_failed
    end

    it "#processing?" do
      response = AppDemo::AiResponse.new(status: "processing")
      expect(response).to be_processing
    end
  end

  describe ".recent" do
    it "returns responses ordered by created_at desc" do
      old = AppDemo::AiResponse.create!(method_name: "simple_ask", prompt_text: "old", status: "completed", created_at: 2.days.ago)
      new_one = AppDemo::AiResponse.create!(method_name: "simple_ask", prompt_text: "new", status: "completed", created_at: 1.hour.ago)

      expect(AppDemo::AiResponse.recent.first).to eq(new_one)
    end
  end
end
