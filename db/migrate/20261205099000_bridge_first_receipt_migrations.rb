# Fork only. Installs that ran the first receipt and purchase migrations (20261123100000-100300
# and 20261123110000) already have these tables, which 20261205100000-100300 create again. This
# brings them to the shape those migrations make and records their versions in place of the old
# ones. The receipt scan's extraction column goes: each scan's raw output is also kept in its
# purchase's ai_metadata.
#
# The migrator decides what to run before it starts, so run this one on its own first:
#   bin/rails db:migrate VERSION=20261205099000
# A no-op on a database that never ran the old migrations.
class BridgeFirstReceiptMigrations < ActiveRecord::Migration[8.1]
  OLD_VERSIONS = %w[20261123100000 20261123100100 20261123100200 20261123100300 20261123110000].freeze
  NEW_VERSIONS = %w[20261205100000 20261205100100 20261205100200 20261205100300].freeze

  def up
    return unless select_value("SELECT 1 FROM schema_migrations WHERE version = '20261123100000'")

    change_table :receipt_scans, bulk: true do |t|
      t.remove :extraction, type: :jsonb, default: {}, null: false
      t.string :read_with
      t.string :read_model
      t.jsonb :extraction_checks
      t.string :client_upload_id
    end
    add_index :receipt_scans, %i[user_id client_upload_id], unique: true, where: "client_upload_id IS NOT NULL"
    add_index :receipt_scans, %i[account_id read_model updated_at], where: "read_with IS NOT NULL",
                                                                    name: "index_receipt_scans_on_account_and_read_model"
    add_index :purchases, %i[user_id inbound_email_message_id], unique: true, where: "inbound_email_message_id IS NOT NULL"

    execute "DELETE FROM schema_migrations WHERE version IN (#{OLD_VERSIONS.map { quote(_1) }.join(', ')})"
    execute "INSERT INTO schema_migrations (version) VALUES #{NEW_VERSIONS.map { "(#{quote(_1)})" }.join(', ')} ON CONFLICT DO NOTHING"
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
