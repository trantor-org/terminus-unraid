# frozen_string_literal: true

# Loads Terminus's screen interrupter with stand-in collaborators and checks a
# button or EXT0 wake: command none, nil or "" moves the playlist forward, and
# identify, screen_wipe and an unknown command keep their upstream result.
# Exits non-zero on any mismatch, so the image build fails when upstream drifts.
# Usage: ruby check-interrupter.rb <interrupter.rb>

module Initable
  def self.[](**fields) = Module.new { fields.each { |name, value| define_method(name) { value } } }
end

module Deps
  def self.[](*keys, **aliases)
    Module.new { attr_accessor(*keys.map { |key| key.to_s.split(".").last }, *aliases.keys) }
  end
end

eval File.read(ARGV.fetch(0)).sub('require "initable"', ""), binding, ARGV[0] # rubocop:disable Security/Eval

Stub = Struct.new(:name) do
  def call(_device, *args, **kwargs) = [name, *args, kwargs]
  def translate(_key, command:) = "Invalid device command: #{command}"
end

interrupter = Terminus::Aspects::Screens::Interrupter.allocate
%w[positioner error identify sleep wipe i18n].each { |name| interrupter.public_send(:"#{name}=", Stub.new(name)) }
Device = Struct.new(:id, :command, :asleep?)
Repository = Struct.new(:device) do
  def update(_id, **) = device
  def find(_id) = device
end

forward = ["positioner", {direction: :forward}]
cases = %w[button EXT0].flat_map do |event|
  [["none", forward], [nil, forward], ["", forward],
   ["identify", ["identify", {}]],
   ["screen_wipe", ["wipe", {}]],
   ["bogus", ["error", "Invalid device command: bogus", {}]]].map { |command, want| [event, command, want] }
end

failures = cases.filter_map do |event, command, want|
  device = Device.new(1, command, false)
  interrupter.device_repository = Repository.new(device)
  got = begin
    interrupter.call device, event:
  rescue StandardError => error
    error
  end
  "#{event} #{command.inspect}: want #{want.inspect}, got #{got.inspect}" unless got == want
end

puts failures.empty? ? "interrupter check: #{cases.size} cases ok" : failures
exit failures.empty?
