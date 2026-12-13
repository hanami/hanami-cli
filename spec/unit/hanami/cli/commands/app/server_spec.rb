# frozen_string_literal: true

RSpec.describe Hanami::CLI::Commands::App::Server do
  subject { described_class.new(server: server) }
  let(:server) { proc { |**| } }

  context "#call" do
    it "invokes server" do
      expect(server).to receive(:call)

      subject.call
    end

    context "it uses Hanami::Port#call port" do
      let(:port) { 7890 }

      it "invokes server" do
        allow(Hanami::Port).to receive(:[]).and_return(port)

        expect(server).to receive(:call).with(hash_including(port: port))

        subject.call
      end
    end

    describe "host" do
      def called_host(**options)
        host = :not_called
        allow(server).to receive(:call) { |**kwargs| host = kwargs[:host] }

        subject.call(**options)

        host
      end

      it "binds to localhost in development" do
        with_envvars("HANAMI_ENV" => "development", "HANAMI_HOST" => "") do
          expect(called_host).to eq "localhost"
        end
      end

      it "leaves the host to the rack handler in other environments" do
        with_envvars("HANAMI_ENV" => "production", "HANAMI_HOST" => "") do
          expect(called_host).to be nil
        end
      end

      it "uses HANAMI_HOST when set" do
        with_envvars("HANAMI_ENV" => "development", "HANAMI_HOST" => "0.0.0.0") do
          expect(called_host).to eq "0.0.0.0"
        end
      end

      it "uses HANAMI_HOST in other environments" do
        with_envvars("HANAMI_ENV" => "production", "HANAMI_HOST" => "0.0.0.0") do
          expect(called_host).to eq "0.0.0.0"
        end
      end

      it "prefers the --host option over HANAMI_HOST" do
        with_envvars("HANAMI_ENV" => "development", "HANAMI_HOST" => "0.0.0.0") do
          expect(called_host(host: "127.0.0.1")).to eq "127.0.0.1"
        end
      end

      it "uses the --env option to decide the environment" do
        with_envvars("HANAMI_ENV" => "development", "HANAMI_HOST" => "") do
          expect(called_host(env: "production")).to be nil
        end
      end
    end
  end
end
