# frozen_string_literal: true

require "rails_helper"

RSpec.describe Datable do
  # Lightweight test class that simulates a JSONB column without ActiveRecord
  let(:test_class) do
    Class.new do
      include ActiveModel::Model
      include Datable

      attr_accessor :data

      data_column :data
    end
  end

  # A second class using a different column name
  let(:custom_column_class) do
    Class.new do
      include ActiveModel::Model
      include Datable

      attr_accessor :metadata

      data_column :metadata
    end
  end

  # Class using both simple and default accessor forms
  let(:mixed_class) do
    Class.new do
      include ActiveModel::Model
      include Datable

      attr_accessor :data

      data_column :data
      json_data_accessors :name, :status
      json_data_accessors(items: { default: [] }, config: { default: {} }, label: { default: "unknown" })
    end
  end

  describe "#data_get" do
    it "returns nil for missing keys" do
      obj = test_class.new(data: { "foo" => "bar" })

      expect(obj.data_get(:missing)).to be_nil
    end

    it "returns nil when the column is nil" do
      obj = test_class.new(data: nil)

      expect(obj.data_get(:anything)).to be_nil
    end

    it "returns the value for an existing key" do
      obj = test_class.new(data: { "score" => 42 })

      expect(obj.data_get(:score)).to eq(42)
    end

    it "converts symbol keys to strings for lookup" do
      obj = test_class.new(data: { "name" => "Alice" })

      expect(obj.data_get(:name)).to eq("Alice")
    end
  end

  describe "#data_set" do
    it "merges into the JSONB column with string keys" do
      obj = test_class.new(data: { "existing" => "value" })
      obj.data_set(:new_key, "new_value")

      expect(obj.data).to eq({ "existing" => "value", "new_key" => "new_value" })
    end

    it "initializes the column hash when nil" do
      obj = test_class.new(data: nil)
      obj.data_set(:key, "value")

      expect(obj.data).to eq({ "key" => "value" })
    end

    it "overwrites existing keys" do
      obj = test_class.new(data: { "key" => "old" })
      obj.data_set(:key, "new")

      expect(obj.data["key"]).to eq("new")
    end
  end

  describe "#data_keys" do
    it "returns keys from the JSONB column" do
      obj = test_class.new(data: { "a" => 1, "b" => 2 })

      expect(obj.data_keys).to eq(%w[a b])
    end

    it "returns empty array when column is nil" do
      obj = test_class.new(data: nil)

      expect(obj.data_keys).to eq([])
    end
  end

  describe ".json_data_accessors (simple form)" do
    it "reads values via the generated accessor" do
      obj = mixed_class.new(data: { "name" => "Acme" })

      expect(obj.name).to eq("Acme")
    end

    it "returns nil when key is not present" do
      obj = mixed_class.new(data: {})

      expect(obj.name).to be_nil
    end

    it "writes values via the generated writer" do
      obj = mixed_class.new(data: {})
      obj.name = "Startup Co"

      expect(obj.data["name"]).to eq("Startup Co")
    end
  end

  describe ".json_data_accessors (default form)" do
    it "returns default when key is nil in JSONB" do
      obj = mixed_class.new(data: {})

      expect(obj.items).to eq([])
      expect(obj.config).to eq({})
      expect(obj.label).to eq("unknown")
    end

    it "returns stored value when key exists" do
      obj = mixed_class.new(data: { "items" => [1, 2], "label" => "custom" })

      expect(obj.items).to eq([1, 2])
      expect(obj.label).to eq("custom")
    end

    it "returns stored falsy values instead of default" do
      obj = mixed_class.new(data: { "label" => false })

      expect(obj.label).to eq(false)
    end

    it "returns stored zero instead of default" do
      obj = mixed_class.new(data: { "label" => 0 })

      expect(obj.label).to eq(0)
    end

    it "returns stored empty string instead of default" do
      obj = mixed_class.new(data: { "label" => "" })

      expect(obj.label).to eq("")
    end

    it "writes values via the generated writer" do
      obj = mixed_class.new(data: {})
      obj.items = [3, 4]

      expect(obj.data["items"]).to eq([3, 4])
    end
  end

  describe "default value duplication" do
    it "returns a dup of mutable array defaults" do
      obj1 = mixed_class.new(data: {})
      obj2 = mixed_class.new(data: {})

      obj1.items << "mutated"

      expect(obj1.items).to eq([])
      expect(obj2.items).to eq([])
    end

    it "returns a dup of mutable hash defaults" do
      obj1 = mixed_class.new(data: {})
      obj2 = mixed_class.new(data: {})

      obj1.config["mutated"] = true

      expect(obj1.config).to eq({})
      expect(obj2.config).to eq({})
    end

    it "returns non-dupable defaults directly" do
      non_dup_class = Class.new do
        include ActiveModel::Model
        include Datable

        attr_accessor :data

        data_column :data
        json_data_accessors(
          flag: { default: true },
          count: { default: 0 },
          nothing: { default: nil }
        )
      end

      obj = non_dup_class.new(data: {})

      expect(obj.flag).to eq(true)
      expect(obj.count).to eq(0)
      expect(obj.nothing).to be_nil
    end
  end

  describe "both forms in the same model" do
    it "supports simple and default accessors together" do
      obj = mixed_class.new(data: { "name" => "Test", "items" => [1] })

      expect(obj.name).to eq("Test")
      expect(obj.items).to eq([1])
      expect(obj.status).to be_nil
      expect(obj.config).to eq({})
    end
  end

  describe "custom column via data_column" do
    it "reads from and writes to the configured column" do
      obj = custom_column_class.new(metadata: { "key" => "val" })

      expect(obj.data_get(:key)).to eq("val")

      obj.data_set(:other, "thing")
      expect(obj.metadata["other"]).to eq("thing")
    end

    it "returns keys from the custom column" do
      obj = custom_column_class.new(metadata: { "a" => 1 })

      expect(obj.data_keys).to eq(%w[a])
    end
  end
end
