# Database cloning is disabled for every example in this shipped spec. The generator's E2E
# validation runs generated-app RSpec with PostgreSQL and the source database available, so a
# real clone here would leave orphaned development databases behind on every E2E run.

require "fileutils"
require "open3"
require "tmpdir"

RSpec.describe "bin/worktree-env" do
  let(:app_root) { File.expand_path("../..", __dir__) }
  let(:script) { File.join(app_root, "bin/worktree-env") }
  let(:tmpdir) { Dir.mktmpdir("worktree-env-spec") }
  let(:env_file) { File.join(tmpdir, ".worktree-env") }
  let(:stub_bin) { File.join(tmpdir, "bin") }
  let(:pg_command_log) { File.join(tmpdir, "postgres-commands.log") }

  before do
    FileUtils.mkdir_p(stub_bin)

    %w[createdb psql dropdb].each do |command|
      path = File.join(stub_bin, command)
      File.write(path, <<~'SH')
        #!/usr/bin/env sh
        printf '%s %s\n' "$(basename "$0")" "$*" >> "$WORKTREE_ENV_SPEC_PG_LOG"
        exit 97
      SH
      FileUtils.chmod(0o755, path)
    end
  end

  after do
    FileUtils.remove_entry(tmpdir) if File.exist?(tmpdir)
  end

  def run_worktree_env(identifier: "contract-linked-worktree", env: {}, args: [])
    requested_path = env.fetch("PATH", ENV.fetch("PATH"))
    command_env = {
      "PATH" => "#{stub_bin}:#{requested_path}",
      "WORKTREE_DB_CLONE" => "0",
      "WORKTREE_ENV_FILE" => env_file,
      "WORKTREE_GIT_DIR" => File.join(tmpdir, "git", "worktrees", "contract"),
      "WORKTREE_GIT_COMMON_DIR" => File.join(tmpdir, "git"),
      "WORKTREE_ID" => identifier,
      "WORKTREE_ENV_ID" => nil,
      "WORKTREE_PORT_MIN" => "43100",
      "WORKTREE_PORT_MAX" => "43120",
      "WORKTREE_ENV_SPEC_PG_LOG" => pg_command_log
    }.merge(env)

    # No caller in this default suite may opt back into cloning. Any future real-clone
    # example must use a separate, explicit WORKTREE_ENV_SPEC_REAL_CLONE opt-in path.
    command_env["WORKTREE_DB_CLONE"] = "0"
    command_env["PATH"] = "#{stub_bin}:#{requested_path}"

    Open3.capture3(command_env, script, *args, chdir: app_root)
  end

  def parsed_env(output)
    output.lines.to_h { |line| line.chomp.split("=", 2) }
  end

  def development_database_name(output)
    parsed_env(output).fetch("DATABASE_URL").delete_prefix("postgresql:///")
  end

  def recorded_pg_commands
    File.exist?(pg_command_log) ? File.readlines(pg_command_log, chomp: true) : []
  end

  it "emits nothing and records nothing for a primary checkout", :aggregate_failures do
    output, error, status = run_worktree_env(
      identifier: nil,
      env: {
        "WORKTREE_GIT_DIR" => ".git",
        "WORKTREE_GIT_COMMON_DIR" => ".git"
      }
    )

    expect(status).to be_success, error
    expect(output).to eq("")
    expect(error).to eq("")
    expect(File).not_to exist(env_file)
  end

  it "writes all four fields for a linked worktree", :aggregate_failures do
    output, error, status = run_worktree_env(identifier: "linked-contract")
    values = parsed_env(output)

    expect(status).to be_success, error
    expect(error).to eq("")
    expect(output.lines.length).to eq(4)
    expect(values.keys).to contain_exactly(
      "PORT",
      "DATABASE_URL",
      "TEST_DATABASE_NAME",
      "WORKTREE_IDENTIFIER"
    )
    expect(values.fetch("DATABASE_URL")).to eq(
      "postgresql:///email_insights_development_linked_contract"
    )
    expect(values.fetch("TEST_DATABASE_NAME")).to eq("email_insights_test_linked_contract")
    expect(values.fetch("WORKTREE_IDENTIFIER")).to eq("linked-contract")
    expect(File.read(env_file)).to eq(output)
  end

  it "allocates a port inside the configured range" do
    output, error, status = run_worktree_env(
      identifier: "custom-port-range",
      env: {
        "WORKTREE_PORT_MIN" => "45210",
        "WORKTREE_PORT_MAX" => "45219"
      }
    )

    expect(status).to be_success, error
    expect(parsed_env(output).fetch("PORT").to_i).to be_between(45_210, 45_219).inclusive
  end

  it "sanitizes database names and hash-truncates long identifiers", :aggregate_failures do
    sanitized_output, sanitized_error, sanitized_status = run_worktree_env(
      identifier: "Feature/ABC--123!!!Thing",
      env: { "WORKTREE_ENV_FILE" => File.join(tmpdir, "sanitized.env") }
    )
    long_output, long_error, long_status = run_worktree_env(
      identifier: "Very Long Identifier! " * 20,
      env: { "WORKTREE_ENV_FILE" => File.join(tmpdir, "long.env") }
    )

    sanitized_values = parsed_env(sanitized_output)
    long_development_name = development_database_name(long_output)
    long_test_name = parsed_env(long_output).fetch("TEST_DATABASE_NAME")

    expect(sanitized_status).to be_success, sanitized_error
    expect(long_status).to be_success, long_error
    expect(sanitized_values.fetch("DATABASE_URL")).to eq(
      "postgresql:///email_insights_development_feature_abc_123_thing"
    )
    expect(sanitized_values.fetch("TEST_DATABASE_NAME")).to eq(
      "email_insights_test_feature_abc_123_thing"
    )
    expect(long_development_name.bytesize).to eq(63)
    expect(long_test_name.bytesize).to be <= 63
    expect(long_development_name).to match(/_[0-9a-f]{8}\z/)
    expect(long_test_name).to match(/_[0-9a-f]{8}\z/)
  end

  it "uses a distinct test-prefixed database name", :aggregate_failures do
    output, error, status = run_worktree_env(identifier: "test-database-contract")
    development_name = development_database_name(output)
    test_name = parsed_env(output).fetch("TEST_DATABASE_NAME")

    expect(status).to be_success, error
    expect(development_name).to start_with("email_insights_development_")
    expect(test_name).to start_with("email_insights_test_")
    expect(test_name).not_to eq(development_name)
  end

  it "re-emits identical values for the same identifier", :aggregate_failures do
    first_output, first_error, first_status = run_worktree_env(identifier: "repeat-contract")
    second_output, second_error, second_status = run_worktree_env(identifier: "repeat-contract")

    expect(first_status).to be_success, first_error
    expect(second_status).to be_success, second_error
    expect(first_error).to eq("")
    expect(second_error).to eq("")
    expect(second_output).to eq(first_output)
    expect(File.read(env_file)).to eq(first_output)
  end

  it "regenerates and warns when the recorded identifier differs", :aggregate_failures do
    File.write(
      env_file,
      <<~ENV
        PORT=43105
        DATABASE_URL=postgresql:///email_insights_development_old_identifier
        TEST_DATABASE_NAME=email_insights_test_old_identifier
        WORKTREE_IDENTIFIER=old-identifier
      ENV
    )

    output, error, status = run_worktree_env(identifier: "new-identifier")
    values = parsed_env(output)

    expect(status).to be_success, error
    expect(error).to include(
      "worktree-env: .worktree-env was for 'old-identifier', regenerating for 'new-identifier'"
    )
    expect(values.fetch("DATABASE_URL")).to eq(
      "postgresql:///email_insights_development_new_identifier"
    )
    expect(values.fetch("WORKTREE_IDENTIFIER")).to eq("new-identifier")
    expect(File.read(env_file)).to eq(output)
  end

  it "regenerates a partial recorded environment silently", :aggregate_failures do
    File.write(env_file, "PORT=43105\nWORKTREE_IDENTIFIER=partial-contract\n")

    output, error, status = run_worktree_env(identifier: "partial-contract")
    values = parsed_env(output)

    expect(status).to be_success, error
    expect(error).to eq("")
    expect(values.keys).to contain_exactly(
      "PORT",
      "DATABASE_URL",
      "TEST_DATABASE_NAME",
      "WORKTREE_IDENTIFIER"
    )
    expect(values.fetch("WORKTREE_IDENTIFIER")).to eq("partial-contract")
    expect(File.read(env_file)).to eq(output)
  end

  it "quotes a metacharacter-containing identifier so the file is safe to eval", :aggregate_failures do
    sentinel = File.join(tmpdir, "INJECTED")
    identifier = "contract; touch #{sentinel}"
    output, error, status = run_worktree_env(identifier: identifier)
    identifier_line = output.lines.find { |line| line.start_with?("WORKTREE_IDENTIFIER=") }

    eval_output, eval_error, eval_status = Open3.capture3(
      "bash",
      "-c",
      'eval "$(cat)"; printf "%s" "$WORKTREE_IDENTIFIER"',
      stdin_data: output
    )

    expect(status).to be_success, error
    expect(identifier_line).to include("\\;")
    expect(eval_status).to be_success, eval_error
    expect(eval_output).to eq(identifier)
    expect(File).not_to exist(sentinel)
  end

  it "prints usage and exits successfully for --help", :aggregate_failures do
    output, error, status = run_worktree_env(identifier: nil, args: ["--help"])

    expect(status).to be_success, error
    expect(output).to match(/usage/i)
    expect(error).to eq("")
    expect(File).not_to exist(env_file)
  end

  it "rejects an unknown flag without recording an environment", :aggregate_failures do
    output, error, status = run_worktree_env(identifier: nil, args: ["--unknown"])

    expect(status).not_to be_success
    expect(output).to eq("")
    expect(error).to match(/usage/i)
    expect(File).not_to exist(env_file)
  end

  it "treats --refresh-db as a flag whether it leads or trails", :aggregate_failures do
    leading_output, leading_error, leading_status = run_worktree_env(
      identifier: nil,
      env: { "WORKTREE_ENV_FILE" => File.join(tmpdir, "leading.env") },
      args: ["--refresh-db", "leading-identifier"]
    )
    trailing_output, trailing_error, trailing_status = run_worktree_env(
      identifier: nil,
      env: { "WORKTREE_ENV_FILE" => File.join(tmpdir, "trailing.env") },
      args: ["trailing-identifier", "--refresh-db"]
    )

    expect(leading_status).to be_success, leading_error
    expect(trailing_status).to be_success, trailing_error
    expect(parsed_env(leading_output).fetch("WORKTREE_IDENTIFIER")).to eq("leading-identifier")
    expect(parsed_env(trailing_output).fetch("WORKTREE_IDENTIFIER")).to eq("trailing-identifier")
  end

  it "issues no PostgreSQL commands when cloning is disabled", :aggregate_failures do
    first_output, first_error, first_status = run_worktree_env(
      identifier: "clone-guard-contract",
      env: {
        "WORKTREE_DB_SOURCE" => "email_insights_development",
        "WORKTREE_DB_CLONE_MAX_MB" => "1",
        "WORKTREE_DB_CLONE_TIMEOUT" => "0.01"
      }
    )
    second_output, second_error, second_status = run_worktree_env(
      identifier: "clone-guard-contract",
      args: ["--refresh-db"]
    )

    expect(first_status).to be_success, first_error
    expect(second_status).to be_success, second_error
    expect(second_output).to eq(first_output)
    expect(first_error).to eq("")
    expect(second_error).to eq("")
    expect(recorded_pg_commands).to be_empty
  end
end
