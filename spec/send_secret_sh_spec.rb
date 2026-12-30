# frozen_string_literal: true

require 'open3'
require 'tmpdir'
require 'fileutils'

RSpec.describe 'send-secret.sh' do
  SCRIPT = File.expand_path('../send-secret.sh', __dir__)
  TOKEN = 'tok_SECRET_VALUE_9f3a'

  let(:tmp) { Dir.mktmpdir('send-secret-spec') }
  let(:bin) { File.join(tmp, 'bin') }
  let(:argv_log) { File.join(tmp, 'ssh-argv') }
  let(:stdin_log) { File.join(tmp, 'ssh-stdin') }

  before do
    FileUtils.mkdir_p(bin)
    fake = File.join(bin, 'ssh')
    File.write(fake, <<~SH)
      #!/bin/bash
      printf '%s\\n' "$@" > "#{argv_log}"
      cat > "#{stdin_log}"
      exit "${FAKE_SSH_EXIT:-0}"
    SH
    FileUtils.chmod(0o755, fake)
  end

  after { FileUtils.remove_entry(tmp) }

  def run_script(*args, input: '', env: {})
    full_env = { 'PATH' => "#{bin}:#{ENV.fetch('PATH')}" }.merge(env)
    Open3.capture3(full_env, SCRIPT, *args, stdin_data: input)
  end

  def ssh_called?
    File.exist?(argv_log)
  end

  def ssh_argv
    File.readlines(argv_log, chomp: true)
  end

  let(:bundle) do
    "Buzzsprout test podcast\nBUZZSPROUT_PODCAST_ID=1234567\nBUZZSPROUT_API_TOKEN=#{TOKEN}\nRotate after the spike\n"
  end

  it 'is valid bash' do
    _out, _err, status = Open3.capture3('bash', '-n', SCRIPT)
    expect(status).to be_success
  end

  describe 'arguments' do
    it 'fails with usage when no name is given' do
      _out, err, status = run_script(input: bundle)
      expect(status.exitstatus).to eq 1
      expect(err).to include('usage')
      expect(err).to include('example')
      expect(ssh_called?).to be false
    end

    it 'fails when given two names' do
      _out, _err, status = run_script('a', 'b', input: bundle)
      expect(status).not_to be_success
      expect(ssh_called?).to be false
    end

    ['bad name', '.hidden', '../escape', 'a/b', 'a;rm -rf', '-flag', 'a$(id)', "a\nb", ''].each do |name|
      it "rejects the name #{name.inspect}" do
        _out, err, status = run_script(name, input: bundle)
        expect(status.exitstatus).to eq 1
        expect(err).to include('NAME may use')
        expect(ssh_called?).to be false
      end
    end

    %w[buzzsprout-test github.readonly a_b 1password x].each do |name|
      it "accepts the name #{name.inspect}" do
        _out, _err, status = run_script(name, input: bundle)
        expect(status).to be_success
      end
    end
  end

describe 'the documented example' do
  it 'accepts a single API=value line and a mixed-case name' do
    _out, err, status = run_script('BuzzsproutAPI', input: "API=dead-beef-123456\n")
    expect(status).to be_success
    expect(err).to include("Sent 'BuzzsproutAPI'")
    expect(err).to include('Keys: API')
    expect(ssh_argv.last).to include('~/.config/agent-secrets/BuzzsproutAPI')
  end

  it 'rejects a lower case key' do
    _out, _err, status = run_script('t', input: "api=dead-beef\n")
    expect(status).not_to be_success
  end
end

  describe 'input checks' do
    it 'refuses empty stdin' do
      _out, err, status = run_script('t', input: '')
      expect(status.exitstatus).to eq 1
      expect(err).to include('nothing on stdin')
      expect(ssh_called?).to be false
    end

    it 'refuses a bundle with no KEY=value line' do
      _out, err, status = run_script('t', input: "just a note\nlower=case\n")
      expect(status.exitstatus).to eq 1
      expect(err).to include('no KEY=value lines')
      expect(ssh_called?).to be false
    end

    it 'does not echo the rejected bundle' do
      out, err, = run_script('t', input: "free text #{TOKEN}\n")
      expect(out + err).not_to include(TOKEN)
    end
  end

  describe 'sending' do
    it 'uses the lima-dev host by default' do
      run_script('t', input: bundle)
      expect(ssh_argv.first).to eq 'lima-dev'
    end

    it 'uses AGENT_HOST when set' do
      run_script('t', input: bundle, env: { 'AGENT_HOST' => 'other-vm' })
      expect(ssh_argv.first).to eq 'other-vm'
    end

    it 'sends the whole bundle on stdin, including lines that are not KEY=value' do
      run_script('t', input: bundle)
      expect(File.read(stdin_log)).to eq bundle
    end

    it 'ends the sent bundle with exactly one newline' do
      run_script('t', input: "A_B=1\n\n\n")
      expect(File.read(stdin_log)).to eq "A_B=1\n"
    end

    it 'keeps the secret out of the ssh arguments' do
      run_script('t', input: bundle)
      expect(ssh_argv.join("\n")).not_to include(TOKEN)
    end

    describe 'the remote command' do
      let(:command) do
        run_script('my-bundle', input: bundle)
        ssh_argv.last
      end

      it 'sets umask 077 and a 700 directory' do
        expect(command).to include('umask 077')
        expect(command).to include('mkdir -p -m 700 ~/.config/agent-secrets')
      end

      it 'writes a temporary file and renames it to the final name' do
        expect(command).to include('cat > ~/.config/agent-secrets/.my-bundle.tmp')
        expect(command).to include('mv ~/.config/agent-secrets/.my-bundle.tmp ~/.config/agent-secrets/my-bundle')
      end
    end
  end

  describe 'output' do
    it 'names the bundle, the host and the keys' do
      _out, err, status = run_script('t', input: bundle)
      expect(status).to be_success
      expect(err).to include("Sent 't' to lima-dev:~/.config/agent-secrets/t")
      expect(err).to include('BUZZSPROUT_PODCAST_ID')
      expect(err).to include('BUZZSPROUT_API_TOKEN')
    end

    it 'never prints a value' do
      out, err, = run_script('t', input: bundle)
      expect(out + err).not_to include(TOKEN)
      expect(out + err).not_to include('1234567')
    end

    it 'lists only the keys, not other lines' do
      _out, err, = run_script('t', input: bundle)
      expect(err).not_to include('Rotate after the spike')
    end
  end

  describe 'when ssh fails' do
    it 'exits non-zero and does not report success' do
      out, err, status = run_script('t', input: bundle, env: { 'FAKE_SSH_EXIT' => '255' })
      expect(status).not_to be_success
      expect(out + err).not_to include('Sent ')
    end
  end
end
