module Rubee
  class Logger
    class << self
      def warn(message:, **options, &block)
        emit(:warn, message:, **options, &block)
      end

      def error(message:, **options, &block)
        emit(:error, message:, **options, &block)
      end

      def critical(message:, **options, &block)
        emit(:critical, message:, **options, &block)
      end

      def info(message:, **options, &block)
        emit(:info, message:, **options, &block)
      end

      def debug(object:, **options, &block)
        emit(:debug, object:, **options, &block)
      end

      def out
        Rubee::Configuration.get_logger || Stdout
      end

      private

      def emit(level, message: nil, object: nil, **options, &block)
        value = message || object.inspect
        out.public_send(level, **(message ? { message:, **options } : { object:, **options }), &block)
        Rubee::LogStore.record(level:, message: value, context: options)
      rescue StandardError
        # Logging must never break the request it is observing.
        nil
      end
    end
  end

  class Stdout
    class << self
      def warn(message:, **options, &block)
        log(:warn, message, options, &block)
      end

      def error(message:, **options, &block)
        log(:error, message, options, &block)
      end

      def critical(message:, **options, &block)
        log(:critical, message, options, &block)
      end

      def info(message:, **options, &block)
        log(:info, message, options, &block)
      end

      def debug(object:, **options, &block)
        log(:debug, object.inspect, options, &block)
      end

      def print_error(message)
        color_puts(message, color: :red)
      end

      def print_info(message)
        color_puts(message, color: :gray)
      end

      def print_warn(message)
        color_puts(message, color: :yellow)
      end

      def print_debug(message)
        color_puts(message)
      end

      def print_critical(message)
        color_puts(message, color: :red, style: :blink)
      end

      def log(severity, message, options = {}, &block)
        time = Time.now.strftime('%Y-%m-%d %H:%M:%S')
        if options.any?
          message = options.map { |k, v| "[#{k}: #{v}]" }.join << " #{message}"
        end
        send("print_#{severity}", "[#{time}] #{severity.upcase} #{message}")

        block&.call(message, options) if block_given?
      end
    end
  end
end
