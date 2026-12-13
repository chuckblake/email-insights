require "fileutils"
require "open3"
require "tmpdir"
require "yaml"

RSpec.describe "Deploy to Render" do
  let(:workflow) { YAML.safe_load_file(".github/workflows/deploy-render.yml") }
  let(:repo) { Dir.mktmpdir("email-insights-release") }
  let(:release) { git("rev-parse", "HEAD^") }

  def git(*args)
    out, err, status = Open3.capture3("git", *args, chdir: repo)
    raise err unless status.success?

    out.strip
  end

  def deploy(sha)
    env = { "GITHUB_REF_NAME" => "v1.9.0", "GITHUB_SHA" => sha }
    script = workflow.dig("jobs", "deploy", "steps").last.fetch("run")
    output, result = Open3.capture2e(env, "bash", "-c", script, chdir: repo)
    [ result.success?, output ]
  end

  before do
    git("init", "-q", "-b", "main")
    git("config", "user.email", "release@example.test")
    git("config", "user.name", "Release test")
    git("init", "--bare", "-q", "remote.git")
    git("remote", "add", "origin", "./remote.git")
    git("commit", "--allow-empty", "-m", "release")
    git("tag", "-a", "v1.9.0", "-m", "release")
    git("commit", "--allow-empty", "-m", "next")
    git("push", "origin", "main")
  end

  after { FileUtils.remove_entry(repo) }

  it "tracks the tag-only workflow in the release runner" do
    expect(YAML.safe_load_file(".cb/config.yml").dig("runner", "release", "deploy_workflow")).to eq(workflow.fetch("name"))
    expect(workflow.fetch("on")).to eq("push" => { "tags" => [ "v[0-9]+.[0-9]+.[0-9]+" ] })
  end

  it "publishes the annotated tag's commit even when main has advanced" do
    git("tag", "v1.10.0-rc1")
    success, output = deploy(git("rev-parse", "v1.9.0"))
    expect(success).to be(true), output
    expect(git("ls-remote", "origin", "refs/heads/render-production").split.first).to eq(release)
  end

  it "rejects a stale release, a moved tag and a commit outside main" do
    git("tag", "v1.10.0")
    expect(deploy(release)).to match([ false, /newer release/ ])
    git("tag", "-d", "v1.10.0")
    git("tag", "-f", "v1.9.0")
    expect(deploy(release)).to match([ false, /tag moved/ ])
    git("update-ref", "refs/remotes/origin/main", release)
    expect(deploy(git("rev-parse", "HEAD"))).to match([ false, /commit on main/ ])
    expect(git("ls-remote", "origin", "refs/heads/render-production")).to be_empty
  end

  it "cannot rewind a production branch that advanced after checkout" do
    git("push", "origin", "HEAD:refs/heads/render-production")
    expect(deploy(release).first).to be(false)
    expect(git("ls-remote", "origin", "refs/heads/render-production").split.first).to eq(git("rev-parse", "HEAD"))
  end
end
