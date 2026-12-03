module.exports = async ({ github, context }) => {
  const currentBranch = context.ref.replace('refs/heads/', '')
  const merges = {
    staging: { head: 'staging', base: 'main' },
    production: { head: 'production', base: 'staging' }
  }
  const merge = merges[currentBranch]

  if (!merge) return

  const commits = await getCommits(merge.base, merge.head)
  const pullRequests = await getMergedPullRequests(commits, merge)

  if (pullRequests.length === 0) {
    console.log(`No non-${merge.base} PRs to merge from ${merge.head} into ${merge.base}.`)
    return
  }

  await prepareMerge(merge, pullRequests)

  async function getCommits(base, head) {
    const commits = []
    let page = 1

    while (true) {
      const response = await github.request('GET /repos/{owner}/{repo}/compare/{basehead}', {
        owner: context.repo.owner,
        repo: context.repo.repo,
        basehead: `${base}...${head}`,
        page,
        per_page: 100
      })

      commits.push(...response.data.commits)
      if (response.data.total_commits <= page * 100) return commits
      page += 1
    }
  }

  async function getMergedPullRequests(commits, { head, base }) {
    const pullRequests = new Map()

    for (const commit of commits) {
      const response = await github.rest.repos.listPullRequestsAssociatedWithCommit({
        owner: context.repo.owner,
        repo: context.repo.repo,
        commit_sha: commit.sha
      })

      for (const pullRequest of response.data) {
        if (
          pullRequest.merged_at &&
          pullRequest.base.ref === head &&
          pullRequest.head.ref !== base
        ) {
          pullRequests.set(pullRequest.number, pullRequest)
        }
      }
    }

    return [...pullRequests.values()]
  }

  async function prepareMerge({ head, base }, pullRequests) {
    const marker = '<!-- hyku-auto-merger -->'
    const date = new Date().toISOString().split('T')[0]
    const title = `\`${head}\` -> \`${base}\` ${date}`
    const pullRequestList = pullRequests.map(pullRequest => `- #${pullRequest.number}`).join('\n')
    const body = `${marker}\nBrings the following changes to \`${base}\`:\n\n${pullRequestList}`

    const openPullRequests = await github.paginate(github.rest.pulls.list, {
      owner: context.repo.owner,
      repo: context.repo.repo,
      state: 'open',
      base,
      per_page: 100
    })
    const prefix = `${head}-to-${base}-`
    const autoMergePullRequest = openPullRequests.find(pullRequest =>
      pullRequest.head.repo?.full_name === `${context.repo.owner}/${context.repo.repo}` &&
      pullRequest.head.ref.startsWith(prefix) && pullRequest.body?.includes(marker)
    )

    if (autoMergePullRequest) {
      console.log(`Updating ${head} -> ${base} PR #${autoMergePullRequest.number}.`)
      // Preserve any conflict-resolution commits on the disposable branch.
      // If this merge conflicts, fail rather than overwrite those resolutions.
      await github.rest.repos.merge({
        owner: context.repo.owner,
        repo: context.repo.repo,
        base: autoMergePullRequest.head.ref,
        head
      })
      await github.rest.pulls.update({
        owner: context.repo.owner,
        repo: context.repo.repo,
        pull_number: autoMergePullRequest.number,
        title,
        body
      })
    } else if (!openPullRequests.some(pullRequest =>
      pullRequest.head.repo?.full_name === `${context.repo.owner}/${context.repo.repo}` &&
      pullRequest.head.ref === head && !pullRequest.body?.includes(marker)
    )) {
      console.log(`Creating ${head} -> ${base} PR.`)
      const source = await github.rest.repos.getBranch({
        owner: context.repo.owner,
        repo: context.repo.repo,
        branch: head
      })
      const branch = `${prefix}${new Date().toISOString().replace(/[:.]/g, '-')}-${context.runId}-${context.runAttempt}`
      await github.rest.git.createRef({
        owner: context.repo.owner,
        repo: context.repo.repo,
        ref: `refs/heads/${branch}`,
        sha: source.data.commit.sha
      })
      await github.rest.pulls.create({
        owner: context.repo.owner,
        repo: context.repo.repo,
        title,
        body,
        head: branch,
        base,
        draft: true
      })
    } else {
      console.log(`A manually opened ${head} -> ${base} PR already exists; leaving it alone.`)
    }
  }
}