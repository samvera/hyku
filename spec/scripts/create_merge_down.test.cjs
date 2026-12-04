const { test } = require('node:test')
const assert = require('node:assert/strict')
const run = require('../../.github/auto-merger.cjs')

function fixture(branch, open = []) {
  const calls = []
  const record = (name, response) => async args => { calls.push([name, args]); return { data: response } }
  const github = {
    request: record('compare', { commits: [{ sha: 'abc' }], total_commits: 1 }),
    rest: {
      repos: {
        listPullRequestsAssociatedWithCommit: record('associated', [{ number: 42, merged_at: 'now', base: { ref: branch }, head: { ref: 'feature' } }]),
        getBranch: record('getBranch', { commit: { sha: 'source-sha' } }),
        merge: record('merge', {})
      },
      git: { createRef: record('createRef', {}) },
      pulls: {
        list: record('list', open),
        create: record('create', {}),
        update: record('update', {})
      }
    },
    paginate: async (method, args) => (await method(args)).data
  }
  return { github, context: { ref: `refs/heads/${branch}`, repo: { owner: 'samvera', repo: 'hyku' }, runId: 123, runAttempt: 1 }, calls }
}

test('creates a disposable production snapshot for the staging PR', async () => {
  const f = fixture('production')
  await run(f)
  const created = f.calls.find(([name]) => name === 'createRef')[1]
  const pr = f.calls.find(([name]) => name === 'create')[1]
  assert.match(created.ref, /^refs\/heads\/production-to-staging-/)
  assert.equal(created.sha, 'source-sha')
  assert.equal(pr.head, created.ref.replace('refs/heads/', ''))
  assert.equal(pr.base, 'staging')
  assert.equal(pr.draft, true)
})

test('creates a disposable staging snapshot for the main PR', async () => {
  const f = fixture('staging')
  await run(f)
  const pr = f.calls.find(([name]) => name === 'create')[1]
  assert.match(pr.head, /^staging-to-main-/)
  assert.equal(pr.base, 'main')
})

test('updates an existing disposable branch without overwriting resolutions', async () => {
  const f = fixture('production', [{ number: 9, body: '<!-- hyku-auto-merger -->', head: { ref: 'production-to-staging-old', repo: { full_name: 'samvera/hyku' } } }])
  await run(f)
  const merge = f.calls.find(([name]) => name === 'merge')[1]
  assert.equal(merge.base, 'production-to-staging-old')
  assert.equal(merge.head, 'production')
  assert.equal(f.calls.find(([name]) => name === 'update')[1].pull_number, 9)
  assert.equal(f.calls.some(([name]) => name === 'createRef'), false)
})

test('does not overwrite a disposable branch when updating it conflicts', async () => {
  const f = fixture('production', [{ number: 9, body: '<!-- hyku-auto-merger -->', head: { ref: 'production-to-staging-old', repo: { full_name: 'samvera/hyku' } } }])
  f.github.rest.repos.merge = async () => { throw new Error('merge conflict') }
  await assert.rejects(run(f), /merge conflict/)
  assert.equal(f.calls.some(([name]) => name === 'update' || name === 'createRef'), false)
})

test('leaves an existing direct branch-to-branch PR alone', async () => {
  const f = fixture('production', [{ head: { ref: 'production', repo: { full_name: 'samvera/hyku' } }, body: '' }])
  await run(f)
  assert.equal(f.calls.some(([name]) => name === 'createRef' || name === 'create' || name === 'merge'), false)
})

test('creates a safe replacement without changing a legacy automated PR', async () => {
  const f = fixture('production', [{ head: { ref: 'production', repo: { full_name: 'samvera/hyku' } }, body: '<!-- hyku-auto-merger -->' }])
  await run(f)
  assert.equal(f.calls.some(([name]) => name === 'create'), true)
  assert.equal(f.calls.some(([name]) => name === 'update' || name === 'merge'), false)
})

test('ignores unrelated manual PRs and fork branches', async () => {
  const f = fixture('production', [{ head: { ref: 'production-to-staging-old', repo: { full_name: 'other/hyku' } }, body: '<!-- hyku-auto-merger -->' }])
  await run(f)
  assert.equal(f.calls.some(([name]) => name === 'create'), true)
})

test('does nothing for an unsupported branch or no qualifying PRs', async () => {
  const unsupported = fixture('feature')
  await run(unsupported)
  assert.equal(unsupported.calls.length, 0)
  const noChanges = fixture('production')
  noChanges.github.rest.repos.listPullRequestsAssociatedWithCommit = async () => ({ data: [] })
  await run(noChanges)
  assert.equal(noChanges.calls.some(([name]) => name === 'createRef'), false)
})
