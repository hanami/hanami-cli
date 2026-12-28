# frozen_string_literal: true

RSpec.describe Hanami::CLI::Server do
  describe "#call" do
    subject { described_class.new(rack_server: rack_server) }

    let(:rack_server) do
      Class.new do
        attr_reader :options

        def start(options)
          @options = options
        end
      end.new
    end

    it "delegates host as Host" do
      subject.call(host: "127.0.0.3")

      expect(subject.rack_server.options[:Host]).to eq("127.0.0.3")
    end

    it "delegates port as Port" do
      subject.call(port: 2000)

      expect(subject.rack_server.options[:Port]).to be(2000)
    end

    describe "Puma listeners" do
      before do
        allow(described_class).to receive(:rack_server_class).and_return(rack_server)
      end

      around do |example|
        with_envvars("HANAMI_ENV" => "development", "HANAMI_HOST" => nil, "HANAMI_PORT" => nil) do
          example.run
        end
      end

      def binds(*arguments, &configure)
        Dry::CLI.new(Hanami::CLI::Commands::App::Server).call(arguments:)
        handlers = defined?(Rackup::Handler) ? Rackup::Handler : Rack::Handler
        config = handlers.get("puma").config(proc {}, rack_server.options)
        config.configure { |_, file| configure.call(file) } if configure
        config.clamp
        config.options[:binds]
      end

      it "uses the development defaults without configured binds" do
        expect(binds).to eq(["tcp://localhost:2300"])
      end

      it "uses environment defaults without configured binds" do
        ENV["HANAMI_HOST"] = "127.0.0.1"
        ENV["HANAMI_PORT"] = "4000"

        expect(binds).to eq(["tcp://127.0.0.1:4000"])
      end

      it "honors HTTP and HTTPS together and keeps a bare port on localhost" do
        ENV["HANAMI_PORT"] = "2300"
        listeners = binds do |file|
          file.port(4000)
          file.ssl_bind("localhost", 2443)
        end

        expect(listeners).to match(["tcp://localhost:4000", a_string_starting_with("ssl://localhost:2443")])
      end

      it "respects an explicitly configured address" do
        listeners = binds { |file| file.bind("tcp://127.0.0.2:4000") }

        expect(listeners).to eq(["tcp://127.0.0.2:4000"])
      end

      it "replaces configured binds when given --host alone" do
        ENV["HANAMI_PORT"] = "3000"
        listeners = binds("--host=localhost") { |file| file.port(4000) }

        expect(listeners).to eq(["tcp://localhost:3000"])
      end

      it "replaces configured binds even when --port explicitly selects the default" do
        ENV["HANAMI_PORT"] = "3000"
        listeners = binds("--port=2300") { |file| file.ssl_bind("localhost", 2443) }

        expect(listeners).to eq(["tcp://localhost:2300"])
      end
    end

    it "delegates config as config" do
      subject.call(config: "config.ru")

      expect(subject.rack_server.options[:config]).to eq("config.ru")
    end

    it "delegates debug as debug" do
      subject.call(debug: true)

      expect(subject.rack_server.options[:debug]).to be(true)
    end

    it "delegates warn as warn" do
      subject.call(warn: true)

      expect(subject.rack_server.options[:warn]).to be(true)
    end
  end
end
