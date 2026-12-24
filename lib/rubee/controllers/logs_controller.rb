require 'json'
require 'time'

module Rubee
  class LogsController < Rubee::BaseController
    def dashboard
      return dashboard_unauthorized unless authorized?

      response_with locals: {
        api_path: dashboard_path + '/api',
        page_sizes: page_sizes,
        default_page_size: default_page_size,
      }
    end

    def index
      return unauthorized unless authorized?

      rows = Rubee::LogStore.search(log_filters)
      response_with object: {
        logs: rows.map { |row| serialize_row(row) },
        count: rows.length,
      }, type: :json, status: 200
    end

    private

    def authorized?
      authorizer = Rubee::Configuration.logging[:dashboard_authorizer]
      authorizer.respond_to?(:call) && authorizer.call(@request)
    rescue StandardError
      false
    end

    def unauthorized
      response_with object: { errors: :unauthorized }, type: :json, status: 403
    end

    def dashboard_unauthorized
      login_path = Rubee::Configuration.logging[:dashboard_login_path]
      return response_with(type: :redirect, to: login_path) if login_path.to_s != ''

      unauthorized
    end

    def log_filters
      {
        severity: params[:severity],
        query: params[:query],
        from: parse_time(params[:from]),
        to: parse_time(params[:to]),
        limit: requested_page_size,
        offset: [params[:offset].to_i, 0].max,
      }
    end

    def parse_time(value)
      value.to_s.empty? ? nil : Time.parse(value.to_s)
    rescue ArgumentError
      nil
    end

    def serialize_row(row)
      row.merge(context: JSON.parse(row[:context].to_s.empty? ? '{}' : row[:context].to_s))
    rescue JSON::ParserError
      row.merge(context: {})
    end

    def dashboard_path
      path = Rubee::Configuration.logging.fetch(:dashboard_path, '/rubee/logs').to_s
      path = "/#{path}" unless path.start_with?('/')
      path.chomp('/')
    end

    def page_sizes
      configured = Array(Rubee::Configuration.logging[:page_sizes]).filter_map do |size|
        value = size.to_i
        value.positive? ? value : nil
      end.uniq.sort
      configured = [25, 50, 100, 250, 500] if configured.empty?
      configured
    end

    def default_page_size
      configured = Rubee::Configuration.logging[:default_page_size].to_i
      page_sizes.include?(configured) ? configured : page_sizes.first
    end

    def requested_page_size
      requested = params[:limit].to_i
      requested = default_page_size unless requested.positive?
      [[requested, page_sizes.first].max, page_sizes.last].min
    end
  end
end
