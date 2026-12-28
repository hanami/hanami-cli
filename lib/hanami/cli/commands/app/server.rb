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
        # The port comes from `--port`, then `HANAMI_PORT`, then the default port.
        #
        # The host comes from `--host`, then `HANAMI_HOST`, then `localhost` in development. In other
        # environments, the host is not passed, and the rack handler uses its own default.
        #
        # Puma uses its configured binds unless given `--host` or `--port`. A bare `port`
        # directive still uses the Hanami host. With no binds, both Hanami defaults apply.
        #
        # Run `bundle exec hanami server -h` to see all the supported options.
        #
        # @api private
        class Server < Command
          DEFAULT_CONFIG_PATH = "config.ru"
          private_constant :DEFAULT_CONFIG_PATH

          HOST_ENV_VAR = "HANAMI_HOST"
          private_constant :HOST_ENV_VAR

          DEVELOPMENT_HOST = "localhost"
          private_constant :DEVELOPMENT_HOST

          desc "Start Hanami app server"

          option :host, default: nil, required: false,
            desc: "The host address to bind to (default: $HANAMI_HOST, or localhost in development)"
          option :port, required: false,
            desc: "The port to run the server on (default: $HANAMI_PORT or #{Hanami::Port::DEFAULT})"
          option :config, default: DEFAULT_CONFIG_PATH, required: false, desc: "Rack configuration file"
          option :debug, default: false, required: false, desc: "Turn on/off debug output", type: :flag
          option :warn, default: false, required: false, desc: "Turn on/off warnings", type: :flag

          # Capture explicit options before either this command or hanami-reloader's
          # override fills in the host and port. Even `--port=2300` is an override.
          module BindOptions
            def call(**options)
              if options[:port]
                # Hanami::Port otherwise treats 2300 as an omitted port and prefers the environment.
                ENV[Hanami::Port::ENV_VAR] = Integer(options[:port]).to_s
              end

              super(**options, default_bind: !options[:host] && !options[:port])
            end
          end

          def self.new(...)
            super.extend(BindOptions)
          end

          def initialize(server: Hanami::CLI::Server.new)
            @server = server
          end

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
