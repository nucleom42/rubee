module Rubee
  class Configuration
    include Singleton
    require_relative '../inits/charged_hash' unless defined?(ChargedHash)
    using ChargedHash

    @configuraiton = {
      app: {
        development: {
          database_url: '',
          port: 7000,
          redis_url: '',
        },
        production: {},
        test: {},
      },
    }

    class << self
      def env
        ENV['RACK_ENV']
      end

      def setup(env, app = :app)
        unless @configuraiton[app.to_sym]
          @configuraiton[app.to_sym] = {
            development: {},
            production: {},
            test: {},
          }
          unless @configuraiton[app.to_sym][env.to_sym]
            @configuraiton[app.to_sym][env.to_sym] = {}
          end
        end

        envs.each do |envi|
          next if respond_to? "#{envi}?"

          define_singleton_method "#{envi}?" do
            envi.to_s == ENV['RACK_ENV']
          end
        end

        yield(self)
      end

      def rubee_support=(value)
        all     = value.fetch(:all, false)
        classes = value.fetch(:classes, [])
        if all
          Rubee::RUBEE_SUPPORT.each do |support_string, klass|
            support_klass = Object.const_get(support_string)
            klass.include(support_klass)
          end
        else
          classes.each { |klass| Rubee::RUBEE_SUPPORT[klass.to_s].include(klass) }
        end
      end

      def database_url=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:database_url] = args[:url].gsub("//", "//#{Rubee::LIB}")
      end

      def redis_url=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:redis_url] = args[:url]
      end

      def async_adapter=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:async_adapter] = args[:async_adapter]
      end

      def threads_limit=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:thread_pool_limit] = args[:value]
      end

      def fibers_limit=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:fiber_pool_limit] = args[:value]
      end

      def db_max_retries=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:db_max_retries] = args[:value]
      end

      def db_retry_delay=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:db_retry_delay] = args[:value]
      end

      def db_busy_timeout=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:db_busy_timeout] = args[:value]
      end

      def logger=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:logger] = args[:logger]
      end

      def logging=(args)
        args[:app] ||= :app
        env = args[:env].to_sym
        @configuraiton[args[:app].to_sym][env][:logging] = {
          enabled: true,
          retention_days: 30,
          levels: %i[debug info warn error critical],
          request_logging: true,
          page_sizes: [25, 50, 100, 250, 500],
          default_page_size: 100,
        }.merge(args.reject { |key, _| %i[app env].include?(key) }.transform_keys(&:to_sym))
      end

      def logging(**args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][ENV['RACK_ENV']&.to_sym || :development][:logging] || {
          enabled: true,
          retention_days: 30,
          levels: %i[debug info warn error critical],
          request_logging: true,
          page_sizes: [25, 50, 100, 250, 500],
          default_page_size: 100,
        }
      end

      def auth=(args)
        args[:app] ||= :app
        args[:env] ||= ENV['RACK_ENV']&.to_sym || :development
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:auth] =
          args.reject { |key, _| %i[app env].include?(key) }.transform_keys(&:to_sym)
      end

      def auth(**args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][ENV['RACK_ENV']&.to_sym || :development][:auth] || {}
      end

      def react=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:react] ||= { on: false }
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:react].merge!(on: args[:on])
      end

      def react(**args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][ENV['RACK_ENV']&.to_sym || :development][:react] || {}
      end

      def pubsub_container=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:pubsub_container] = args[:pubsub_container]
      end

      def middlewares=(args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][args[:env].to_sym][:middlewares] = args[:middlewares]
      end

      def middlewares(**args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][ENV['RACK_ENV']&.to_sym || :development][:middlewares] || []
      end

      def pubsub_container(**args)
        args[:app] ||= :app
        @configuraiton[args[:app].to_sym][ENV['RACK_ENV']&.to_sym || :development][:pubsub_container] || ::Rubee::PubSub::Redis.instance
      end

      def method_missing(method_name, *args)
        return unless method_name.to_s.start_with?('get_')

        app_name = args[0] || :app
        @configuraiton[app_name.to_sym][ENV['RACK_ENV']&.to_sym || :development]
          &.[](method_name.to_s.delete_prefix('get_').to_sym)
      end

      def envs(app_name = :app)
        @configuraiton[app_name.to_sym].keys
      end
    end
  end
end
