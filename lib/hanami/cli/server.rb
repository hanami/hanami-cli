# frozen_string_literal: true

require "rackup"

# On Rack 2, rackup resolves to 1.0.x, an empty gem with no Rackup::Server. Use Rack::Server
# instead, which needs rack to be loaded.
#
# Rack 2's Rack::Server also requires ostruct (via Rack::ShowExceptions), which is why hanami-cli
# depends on the ostruct gem. Remove that dependency (see repo-sync.yml) along with Rack 2 support.
require "rack" unless defined?(Rackup::Server)

module Hanami
  module CLI
    # @since 2.0.0
    # @api private
    class Server
      # @since 2.0.0
      # @api private
      attr_reader :rack_server

      # @since 2.0.0
      # @api private
      RACK_FALLBACK_OPTIONS = {
        host: :Host,
        port: :Port
      }.freeze

      # @since 2.0.0
      # @api private
      OVERRIDING_OPTIONS = {
        config: :config,
        debug: :debug,
        warn: :warn
      }.freeze

      def self.rack_server_class
        if defined?(Rackup::Server)
          Rackup::Server
        else
          Rack::Server
        end
      end

      # @since 2.0.0
      # @api private
      def initialize(rack_server: self.class.rack_server_class)
        @rack_server = rack_server
      end

      # @since 2.0.0
      # @api private
      def call(**options)
        rack_server.start(Hash[
          extract_rack_fallback_options(options) + extract_overriding_options(options)
        ])
      end

      private

      def extract_rack_fallback_options(options)
        pairs = RACK_FALLBACK_OPTIONS.filter_map do |(name, rack_name)|
          options[name] && [rack_name, options[name]]
        end

        # Puma treats options outside this list as defaults. This lets its config file
        # supply multiple binds without losing the development host for a bare `port`.
        if options[:default_bind]
          pairs << [:user_supplied_options, OVERRIDING_OPTIONS.values + [:app]]
        end

        pairs
      end

      def extract_overriding_options(options)
        OVERRIDING_OPTIONS.map do |(name, rack_name)|
          [rack_name, options[name]]
        end
      end
    end
  end
end
