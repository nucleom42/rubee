require 'digest'
require 'securerandom'
require 'date'
require 'time'
require 'rack/request'

module Rubee
  class AuthTokenMiddleware
    def initialize(app, req)
      @app = app
      @request = req
    end

    def call(env)
      authenticate_request(env)
      @app.call(env)
    end

    private

    def authenticate_request(env)
      if valid_access_token?(access_token_from_request(env))
        mark_request_as_authenticated(env)
      else
        refresh_authentication(env)
      end
    end

    def access_token_from_request(env)
      authorization_token(env) || request_cookie(env, 'jwt')
    end

    def authorization_token(env)
      authorization_header = env['HTTP_AUTHORIZATION']
      return unless authorization_header

      authorization_header[/^Bearer (.*)$/, 1]
    end

    def request_cookie(env, name)
      Rack::Request.new(env).cookies[name] || @request.cookies[name]
    end

    def valid_access_token?(token)
      payload = decode_access_token(token)
      return false if payload.empty?

      user_model = model_from_name(payload[:klass])
      login_attributes = payload[:login]
      return false unless user_model && login_attributes

      user_model.where(login_attributes.transform_keys(&:to_sym)).any?
    end

    def decode_access_token(token)
      return {} unless token

      ::JWT.decode(token, AuthTokenable.key, true, algorithm: 'HS256').first.transform_keys(&:to_sym)
    rescue StandardError
      {}
    end

    def model_from_name(model_name)
      model_name.to_s.split('::').reject(&:empty?).inject(Object) do |namespace, constant_name|
        namespace.const_get(constant_name)
      end
    rescue StandardError
      nil
    end

    def mark_request_as_authenticated(env)
      env['rack.session'] ||= {}
      env['rack.session']['authentificated'] = true
    end

    def refresh_authentication(env)
      refreshed_cookies = refresh_access_token(env)
      return unless refreshed_cookies

      env['rubee.auth_refreshed_set_cookie'] =
        refreshed_cookies['Set-Cookie'] || refreshed_cookies['set-cookie']
    end

    def refresh_access_token(env)
      refresh_token = request_cookie(env, AuthTokenable.refresh_cookie)
      return unless refresh_token

      refresh_token_record = refresh_token_record_for(refresh_token)
      return unless usable_refresh_token?(refresh_token_record)

      return unless find_refresh_token_user(refresh_token_record)

      rotate_refresh_token(refresh_token_record)
      issue_refreshed_tokens(refresh_token_record, env)
    rescue StandardError
      nil
    end

    def refresh_token_record_for(raw_token)
      find_refresh_token(raw_token)
    end

    def find_refresh_token(raw_token)
      Rubee::SequelObject::DB[:refresh_tokens]
        .where(token_hash: AuthTokenable.refresh_token_hash(raw_token))
        .first
    end

    def usable_refresh_token?(refresh_token_record)
      return false unless refresh_token_record
      return false if refresh_token_record[:revoked_at]
      return false if refresh_token_expired?(refresh_token_record)

      true
    end

    def refresh_token_expired?(refresh_token_record)
      expires_at = refresh_token_record[:expires_at]
      expires_at && Time.parse(expires_at.to_s) < Time.now
    end

    def find_refresh_token_user(refresh_token_record)
      user_model = model_from_name(refresh_token_record[:user_class])
      return unless user_model

      login_field = refresh_token_record[:login_field].to_sym
      user_model.where(login_field => refresh_token_record[:login_value]).first
    end

    def rotate_refresh_token(refresh_token_record)
      now = Time.now
      Rubee::SequelObject::DB[:refresh_tokens]
        .where(id: refresh_token_record[:id])
        .update(revoked_at: now, updated: now)
    end

    def issue_refreshed_tokens(refresh_token_record, env)
      login_field = refresh_token_record[:login_field].to_sym
      login_value = refresh_token_record[:login_value]
      user_model = model_from_name(refresh_token_record[:user_class])
      access_token = issue_access_token(user_model, login_field, login_value)
      new_refresh_token = issue_refresh_token(user_model, login_field, login_value)

      mark_request_as_authenticated(env)
      refreshed_cookie_headers(access_token, new_refresh_token)
    end

    def issue_access_token(user_model, login_field, login_value)
      payload = {
        login: { login_field => login_value },
        klass: user_model.name,
        exp: Time.now.to_i + AuthTokenable.expire,
      }
      ::JWT.encode(payload, AuthTokenable.key, 'HS256')
    end

    def issue_refresh_token(user_model, login_field, login_value)
      raw_token = SecureRandom.hex(32)
      now = Time.now

      Rubee::SequelObject::DB[:refresh_tokens].insert(
        token_hash: AuthTokenable.refresh_token_hash(raw_token),
        user_class: user_model.name,
        login_field: login_field.to_s,
        login_value: login_value.to_s,
        expires_at: now + AuthTokenable.refresh_expire,
        revoked_at: nil,
        created: now,
        updated: now
      )

      raw_token
    end

    def refreshed_cookie_headers(access_token, refresh_token)
      {
        'Set-Cookie' => [
          "jwt=#{access_token}; path=/; httponly; secure",
          "#{AuthTokenable.refresh_cookie}=#{refresh_token}; path=/; httponly; secure",
        ],
      }
    end
  end
end
