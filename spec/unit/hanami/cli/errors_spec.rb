# frozen_string_literal: true

RSpec.describe Hanami::CLI::CommandFailedError do
  it "includes the command's output in its message" do
    error = Hanami::CLI::BundleInstallError.new("Could not find gem 'nope'.\nRun `bundle install`.\n")

    expect(error.message).to eq <<~MSG.chomp
      `bundle install` failed

      Could not find gem 'nope'.
      Run `bundle install`.
    MSG
  end

  it "keeps its message short when the command had no output" do
    expect(Hanami::CLI::HanamiInstallError.new("").message).to eq "`hanami install` failed"
    expect(Hanami::CLI::HanamiInstallError.new(nil).message).to eq "`hanami install` failed"
  end

  it "includes the full command for a failed `hanami` command" do
    error = Hanami::CLI::HanamiExecError.new("assets compile", "boom")

    expect(error.message).to eq "`bundle exec hanami assets compile` failed\n\nboom"
    expect(error.summary).to eq "`bundle exec hanami assets compile` failed"
  end
end
