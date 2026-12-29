# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "quick_service"
require "stringio"
require "tmpdir"
require "test/unit"

# A stand-in for launchctl that keeps the state of the services in memory.
class FakeLaunchd
  Job = Struct.new(:plist, :running, :pid)

  attr_reader :calls, :jobs

  def initialize
    @calls = []
    @jobs = {}
    @next_pid = 100
  end

  def call(*command)
    @calls << command
    _executable, subcommand, *args = command
    output, exit_status = public_send(:"handle_#{subcommand}", *args)
    QuickService::CommandRunner::Result.new(command: command, output: output.to_s, exit_status: exit_status)
  end

  def subcommands
    calls.map { |command| command[1] }
  end

  def load(label, running: true)
    @jobs[label] = Job.new(nil, running, running ? next_pid : nil)
  end

  def handle_print(target)
    job = @jobs[label_of(target)]
    return ["Could not find service", 113] unless job

    state = job.running ? "running" : "not running"
    output = "#{target} = {\n\tstate = #{state}\n"
    output += "\tpid = #{job.pid}\n" if job.pid
    ["#{output}\tlast exit code = 0\n}\n", 0]
  end

  def handle_bootstrap(_domain, path)
    plist = File.read(path)
    label = plist[%r{<key>Label</key>\s*<string>([^<]+)</string>}, 1]
    return ["Bootstrap failed: 5: Input/output error", 5] if @jobs.key?(label)

    # Like launchd, runs the job on load only when one of these keys is true.
    running = plist.match?(%r{<key>(?:RunAtLoad|KeepAlive)</key>\s*<true/>})
    @jobs[label] = Job.new(path, running, running ? next_pid : nil)
    ["", 0]
  end

  def handle_bootout(target)
    return ["Boot-out failed: 3: No such process", 3] unless @jobs.delete(label_of(target))

    ["", 0]
  end

  def handle_enable(_target)
    ["", 0]
  end

  def handle_kickstart(*args)
    job = @jobs[label_of(args.last)]
    return ["Could not find service", 113] unless job

    job.running = true
    job.pid = next_pid if args.include?("-k") || job.pid.nil?
    ["", 0]
  end

  def handle_kill(_signal, target)
    @jobs.key?(label_of(target)) ? ["", 0] : ["Could not find service", 113]
  end

  private

  def label_of(target)
    target.split("/").last
  end

  def next_pid
    @next_pid += 1
  end
end

module QuickServiceTestHelpers
  def tmpdir
    @tmpdir ||= Dir.mktmpdir("quick_service")
  end

  def teardown
    FileUtils.remove_entry(@tmpdir) if @tmpdir
    QuickService.reset_configuration!
    super
  end

  def build_configuration(&block)
    configuration = QuickService::Configuration.new
    configuration.root = File.join(tmpdir, "blog")
    configuration.launch_agents_dir = File.join(tmpdir, "LaunchAgents")
    configuration.state_dir = File.join(tmpdir, "state")
    configuration.domain = "gui/501"
    configuration.path = "/usr/bin:/bin"
    block&.call(configuration)
    configuration
  end
end

Test::Unit::TestCase.include(QuickServiceTestHelpers)
