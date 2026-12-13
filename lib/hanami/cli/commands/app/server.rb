# frozen_string_literal: true

require "hanami"
require "hanami/port"
require_relative "../app"
require_relative "../../server"

module Hanami
  module CLI
    module Commands
      module App
        # Launch Hanami web server.
        #
        # It's intended to be used only on development. For production, you
        # should use the rack handler command directly (i.e. `bundle exec puma
        # -C config/puma.rb`).
        #
        # The server is just a thin wrapper on top of Rack::Server.
        #
        # The port is always passed to the rack server, from `--port`, then `HANAMI_PORT`, then the
        # default port. Because of this, Puma ignores the binds in `config/puma.rb`.
        #
        # The host comes from `--host`, then `HANAMI_HOST`, then `localhost` in development. In other
        # environments, the host is not passed, and the rack handler uses its own default.
        #
        # Run `bundle exec hanami server -h` to see all the supported options.
        #
        # @since 2.0.0
        # @api private
        class Server < Command
          # @api private
          DEFAULT_CONFIG_PATH = "config.ru"
          private_constant :DEFAULT_CONFIG_PATH

          # @api private
          HOST_ENV_VAR = "HANAMI_HOST"
          private_constant :HOST_ENV_VAR

          # @api private
          DEVELOPMENT_HOST = "localhost"
          private_constant :DEVELOPMENT_HOST

          desc "Start Hanami app server"

          option :host, default: nil, required: false,
            desc: "The host address to bind to (default: $HANAMI_HOST, or localhost in development)"
          option :port, default: Hanami::Port::DEFAULT, required: false,
            desc: "The port to run the server on (falls back to the rack handler)"
          option :config, default: DEFAULT_CONFIG_PATH, required: false, desc: "Rack configuration file"
          option :debug, default: false, required: false, desc: "Turn on/off debug output", type: :flag
          option :warn, default: false, required: false, desc: "Turn on/off warnings", type: :flag

          # @since 2.0.0
          # @api private
          def initialize(server: Hanami::CLI::Server.new)
            @server = server
          end

          # @since 2.0.0
          # @api private
          def call(port: Hanami::Port::DEFAULT, host: nil, **kwargs)
            server.call(port: Hanami::Port[port], host: host || default_host, **kwargs)
          end

          private

          attr_reader :server

          # Returns the host to bind to when no `--host` is given.
          #
          # In development, use localhost so the server is not reachable from other machines on the
          # network. In other environments, return nil so Puma picks the host. It listens on all
          # interfaces, as before.
          #
          # An empty `HANAMI_HOST` counts as unset, since Puma would read it as all interfaces.
          def default_host
            env_host = ENV[HOST_ENV_VAR]
            return env_host unless env_host.nil? || env_host.empty?

            DEVELOPMENT_HOST if Hanami.env?(:development)
          end
        end
      end
    end
  end
end
