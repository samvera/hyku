# frozen_string_literal: true

require 'yaml'
require 'spec_helper'

RSpec.describe 'Draft Release Notes workflow' do
  let(:workflow) { File.read(Rails.root.join('.github', 'workflows', 'release-draft.yml')) }
  let(:steps) { YAML.safe_load(workflow).fetch('jobs').fetch('draft').fetch('steps') }

  it 'does not trigger for version-file-only pushes' do
    expect(workflow).to match(/^    paths-ignore:\n      - config\/initializers\/version\.rb$/)
  end

  it 'skips bot-generated version bump commits' do
    expect(workflow).to match(/^  draft:\n(?:    #.*\n)*    if: \$\{\{ !startsWith\(github\.event\.head_commit\.message, 'Bump version to v'\) \}\}$/)
  end

  it 'resolves a version without writing a release' do
    resolver = steps.find { |step| step['id'] == 'next-version' }
    expect(resolver.fetch('with')).to include('dry-run' => true)
    expect(resolver.fetch('with')).not_to have_key('disable-releaser')
  end

  it 'writes an unpublished draft using the version-file calculation' do
    drafter = steps.find { |step| step['name'] == 'Draft release notes with resolved version' }
    expect(drafter.fetch('with')).to include(
      'publish' => false,
      'version' => '${{ steps.bump.outputs.version }}',
      'name' => 'v${{ steps.bump.outputs.version }}',
      'tag' => 'v${{ steps.bump.outputs.version }}'
    )
    expect(drafter.fetch('with')).not_to have_key('dry-run')
  end
end
