# frozen_string_literal: true

require 'minitest/autorun'
require 'yaml'
require 'tmpdir'
require 'fileutils'
require 'open3'

class ReportWorkflowTest < Minitest::Test
  def setup
    workflow = YAML.safe_load_file(File.expand_path('../../.github/workflows/build-test-lint.yaml', __dir__))
    @report = workflow.fetch('jobs').fetch('reports')
  end

  def test_report_job_keeps_publishing_contract_and_selects_only_spec_artifacts
    assert_equal 'reports / Publish Lint and Test Results', @report['name']
    assert_equal 'always()', @report.fetch('if')
    assert_equal %w[test lint single-tenant-test], @report.fetch('needs')
    assert_equal({ 'checks' => 'write', 'pull-requests' => 'write', 'contents' => 'read', 'issues' => 'read' }, @report.fetch('permissions'))
    steps = @report.fetch('steps')
    download = steps.find { |step| step['uses'] == 'actions/download-artifact@v7' }
    assert_equal({ 'pattern' => 'spec-reports-*', 'path' => 'artifacts', 'merge-multiple' => true }, download.fetch('with'))
    %w[spec-reports-0 spec-reports-1 spec-reports-2].each { |name| assert File.fnmatch?(download['with']['pattern'], name) }
    %w[docker-compose-logs-0 samvera~hyku~ABC.dockerbuild].each { |name| refute File.fnmatch?(download['with']['pattern'], name) }
    publish = steps.find { |step| step['uses'] == 'EnricoMi/publish-unit-test-result-action@v2' }
    assert_equal({ 'files' => 'artifacts/**/*.xml', 'action_fail_on_inconclusive' => true, 'fail_on' => 'test failures' }, publish.fetch('with'))
  end

  def test_report_xml_is_required_before_publishing
    steps = @report.fetch('steps')
    validation = steps.find { |step| step['name'] == 'Require test reports' }
    assert_operator steps.index(validation), :<, steps.index { |step| step['uses'] == 'EnricoMi/publish-unit-test-result-action@v2' }
    Dir.mktmpdir do |dir|
      _output, status = Open3.capture2e('bash', '-e', '-c', validation.fetch('run'), chdir: dir)
      refute status.success?, 'missing reports must fail'
      FileUtils.mkdir_p(File.join(dir, 'artifacts', 'nested'))
      File.write(File.join(dir, 'artifacts', 'nested', 'rspec-0.xml'), '<testsuites/>')
      _output, status = Open3.capture2e('bash', '-e', '-c', validation.fetch('run'), chdir: dir)
      assert status.success?, 'existing report must pass'
    end
  end
end
