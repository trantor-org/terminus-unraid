# frozen_string_literal: true

# Loads Terminus's log create action with stand-in collaborators and checks the
# device lookup: a blank or missing Access-Token matches the device that has no
# API key (as /api/display does), a key matches its own device, and an unknown
# key is not found. Exits non-zero on any mismatch, so the image build fails when
# upstream drifts.
# Usage: ruby check-log-create.rb <create.rb>

module Deps
  def self.[](*keys, **aliases)
    Module.new { attr_accessor(*keys.map { it.to_s.split(".").last.to_sym }, *aliases.keys) }
  end
end

module Refines; module Actions; module Response; end; end; end

module Terminus
  module Actions
    module API
      class Base
        attr_accessor :problem

        def self.params(&) = nil

        def translate(key) = key
      end
    end
  end
end

load File.expand_path(ARGV.fetch(0))

Device = Struct.new(:id, :api_key)
Request = Struct.new(:token) do
  def params = Struct.new(:valid?, :to_h).new(true, {})
  def get_header(_name) = token
end
Response = Struct.new(:status) do
  def with_details(details) = self.status = details.fetch(:status)
end

DEVICES = [Device.new(1, nil), Device.new(2, "secret")].freeze

saved = []
action = Terminus::Actions::API::Log::Create.allocate
action.logger = Object.new.tap { |stub| def stub.error(*) = nil }
action.problem = Object.new.tap { |stub| def stub.[](**details) = details }
action.transformer = ->(_) { [{}] }
action.device_repository = Object.new.tap { |stub| def stub.find_by(api_key:) = DEVICES.find { it.api_key == api_key } }
action.log_repository = Object.new.tap { |stub| stub.define_singleton_method(:create) { saved << it[:device_id] } }

cases = [["", 204, [1]], [nil, 204, [1]], ["secret", 204, [2]], ["nope", :not_found, []]]

failures = cases.filter_map do |token, status, devices|
  saved.clear
  response = Response.new
  action.send :handle, Request.new(token), response
  got = [response.status, saved.dup]
  "Access-Token #{token.inspect}: want #{[status, devices].inspect}, got #{got.inspect}" unless got == [status, devices]
end

puts failures.empty? ? "log create check: #{cases.size} cases ok" : failures
exit failures.empty?
