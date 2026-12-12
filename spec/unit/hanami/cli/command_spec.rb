# frozen_string_literal: true

RSpec.describe Hanami::CLI::Command do
  describe ".new" do
    let(:stdout) { StringIO.new }
    let(:memory_fs) { Hanami::CLI::Files.new(memory: true, stdout:) }

    it "takes the fs without passing it to #initialize" do
      command_class = Class.new(described_class) do
        attr_reader :dep

        def initialize(dep: nil)
          @dep = dep
        end
      end

      command = command_class.new(fs: memory_fs, dep: "dep")

      expect(command.dep).to eq "dep"
      expect(command.fs).to be memory_fs
    end

    it "makes the fs available inside #initialize" do
      command_class = Class.new(described_class) do
        attr_reader :seen_fs

        def initialize
          @seen_fs = fs
        end
      end

      expect(command_class.new(fs: memory_fs).seen_fs).to be memory_fs
    end

    it "builds an fs reporting to the command's own stdout when not given one" do
      # Calling the reporter directly keeps this about the wiring, with no file system to clean up
      described_class.new(stdout:).fs.send(:created, "some/file.rb")

      expect(stdout.string).to eq "  create  some/file.rb\n"
    end
  end

  describe "#step" do
    subject(:command) { described_class.new(stdout:, stderr:) }

    let(:stdout) { StringIO.new }
    let(:stderr) { StringIO.new }

    it "prints a success line with the time taken, and returns the block's value" do
      allow(Process).to receive(:clock_gettime).with(Process::CLOCK_MONOTONIC).and_return(10.0, 11.24)

      expect(command.send(:step, "do thing") { :result }).to eq :result

      expect(stdout.string).to eq "  ✓ do thing in 1.2s\n"
    end

    it "prints a failure line and the stderr when the block returns an unsuccessful system call result" do
      result = Hanami::CLI::SystemCall::Result.new(exit_code: 1, stdout: "", stderr: "oops\n")

      command.send(:step, "do thing") { result }

      expect(stdout.string).to eq "  ✗ do thing\n    oops\n"
    end

    it "prints a failure line and raises again when the block raises" do
      expect { command.send(:step, "do thing") { raise "boom" } }.to raise_error("boom")

      expect(stdout.string).to eq "  ✗ do thing\n"
    end

    it "prints the output of a failed command below the failure line, and raises again with only the summary" do
      expect {
        command.send(:step, "bundle install") { raise Hanami::CLI::BundleInstallError.new("oops\n") }
      }.to raise_error(Hanami::CLI::BundleInstallError, "`bundle install` failed")

      expect(stdout.string).to eq "  ✗ bundle install\n    oops\n"
    end
  end
end
