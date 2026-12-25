require 'json'

module Rubee
  class LogStore
    LEVELS = %i[debug info warn error critical].freeze

    class << self
      def enabled?
        Rubee::Configuration.logging.fetch(:enabled, false)
      end

      def record(level:, message:, context: {})
        return unless enabled_for?(level)
        return unless database_ready?

        Rubee::SequelObject::DB[:rubee_logs].insert(
          severity: level.to_s,
          message: message.to_s,
          context: JSON.generate(context || {}),
          source: context[:class_name] || context['class_name'] || context[:source] || context['source'],
          method: context[:method] || context['method'],
          request_id: context[:request_id] || context['request_id'],
          request_method: context[:request_method] || context['request_method'],
          path: context[:path] || context['path'],
          status: context[:status] || context['status'],
          duration_ms: context[:duration_ms] || context['duration_ms'],
          remote_ip: context[:remote_ip] || context['remote_ip'],
          user_agent: context[:user_agent] || context['user_agent'],
          created: Time.now,
        )
      rescue StandardError
        nil
      end

      def purge!
        return unless database_ready?

        retention_days = Rubee::Configuration.logging[:retention_days].to_i
        return if retention_days <= 0

        Rubee::SequelObject::DB[:rubee_logs]
          .where { created < Time.now - retention_days * 86_400 }
          .delete
      rescue StandardError
        nil
      end

      def search(filters = {})
        return [] unless database_ready?

        query = Rubee::SequelObject::DB[:rubee_logs].order(Sequel.desc(:created))
        query = query.where(severity: filters[:severity].to_s) if filters[:severity].to_s != ''
        query = query.where(Sequel.ilike(:message, "%#{escape_like(filters[:query])}%")) if filters[:query].to_s != ''
        query = query.where { created >= filters[:from] } if filters[:from]
        query = query.where { created <= filters[:to] } if filters[:to]
        query.limit(filters.fetch(:limit, 100).to_i).offset(filters.fetch(:offset, 0).to_i).all
      rescue StandardError
        []
      end

      private

      def enabled_for?(level)
        config = Rubee::Configuration.logging
        enabled? && Array(config.fetch(:levels, LEVELS)).map(&:to_sym).include?(level.to_sym)
      end

      def database_ready?
        defined?(Rubee::SequelObject::DB) && Rubee::SequelObject::DB.tables.include?(:rubee_logs)
      end

      def escape_like(value)
        value.to_s.gsub(/[\\%_]/) { |char| "\\#{char}" }
      end
    end
  end
end
