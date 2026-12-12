# frozen_string_literal: true

class CreateJourneyAddressReservations < ActiveRecord::Migration[8.2]
  def up
    create_table :journey_address_reservations do |t|
      t.string :address_digest, null: false
      t.index :address_digest, unique: true
    end
    backfill
  end

  # Reserve every stored profile digest. Existing reservations win, so a rerun adds nothing.
  def backfill
    execute <<~SQL
      INSERT INTO journey_address_reservations (address_digest)
      SELECT DISTINCT address_digest FROM journey_profiles
      ON CONFLICT (address_digest) DO NOTHING
    SQL
  end

  # Dropping the table would forget issued addresses that cannot be reconstructed.
  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
