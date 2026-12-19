require_relative '../test_helper'
require 'tmpdir'

describe 'Rubee::CLI::Db' do
  it 'copies the refresh token migration when a project does not have it' do
    Dir.mktmpdir do |target_dir|
      migration_path = File.join(target_dir, 'db/create_refresh_tokens.rb')
      source_path = File.join(Rubee::ROOT_PATH, 'lib/db/create_refresh_tokens.rb')

      Rubee::CLI::Db.send(:ensure_migration_file, source_path, migration_path)

      _(File.exist?(migration_path)).must_equal(true)
      _(File.read(migration_path)).must_include('class CreateRefreshTokens')
    end
  end

  it 'runs the refresh token migration as part of db init' do
    Rubee::SequelObject::DB.drop_table(:refresh_tokens) if Rubee::SequelObject::DB.tables.include?(:refresh_tokens)

    previous_env = ENV['RACK_ENV']
    ENV['RACK_ENV'] = 'test'
    Rubee::CLI::Db.init([])

    _(Rubee::SequelObject::DB.tables).must_include(:refresh_tokens)
  ensure
    ENV['RACK_ENV'] = previous_env
  end

  describe 'when run db run:all with no ENV set' do
    it 'goes with no errors' do
      out = capture_stdout do
        Rubee::CLI::Command.new(['db', 'run:create_dummies']).call
      end

      _(out).must_equal(
        "\e[0;36mRun create_dummies file for test env\e[0m
\e[0;32mMigration for create_dummies completed\e[0m
"
      )

      Rubee::SequelObject::DB.drop_table(:dummies)
    end

    it 'cretes dummies table' do
      Rubee::SequelObject::DB.drop_table(:dummies) if Rubee::SequelObject::DB.tables.include?(:dummies)

      _(Rubee::SequelObject::DB.tables.include?(:dummies)).must_equal false
      Rubee::CLI::Command.new(['db', 'run:create_dummies']).call
      _(Rubee::SequelObject::DB.tables.include?(:dummies)).must_equal true

      Rubee::SequelObject::DB.drop_table(:dummies)
    end
  end
end
