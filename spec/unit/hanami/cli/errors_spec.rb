# frozen_string_literal: true

RSpec.describe Hanami::CLI::Error do
  it "prints its message after a styled label" do
    error = described_class.new("something went wrong")

    expect(error.styled_message).to eq Hanami::CLI::Styles::FAILURE["Error:"] + " " + "something went wrong"
    expect(error.styled_message.plain).to eq "Error: something went wrong"
  end

  it "keeps its message plain, without the label" do
    expect(described_class.new("something went wrong").message).to eq "something went wrong"
  end

  it "labels a new message given when raised again" do
    error = Hanami::CLI::BundleInstallError.new("boom")

    expect(error.exception(error.summary).styled_message.plain).to eq "Error: `bundle install` failed"
  end

  it "is printed with its label by the CLI" do
    cli = Dry::CLI.new(Class.new(Dry::CLI::Command) { def call(**) = raise(Hanami::CLI::Error, "nope") })
    stderr = StringIO.new

    cli.call(arguments: [], stderr:, exit: ->(_) {})

    expect(stderr.string).to eq "Error: nope\n"
  end
end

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
