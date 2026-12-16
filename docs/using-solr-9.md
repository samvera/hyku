# Upgrading from Solr 8 to Solr 9

**Breaking change.** Hyku's `solr/conf` configset no longer loads on Solr 8. It needs Solr 9.11
or later in the 9.x series. Solr 9.10 loads it today but isn't tested. Solr 10 doesn't work yet
([#3654](https://github.com/samvera/hyku/issues/3654)).

## Server requirements

| Setting | Notes |
|---|---|
| `SOLR_MODULES=analysis-extras,extraction` | Already set in Hyku's compose files. Set it yourself on any other Solr server. |
| A [Tika Server](https://hub.docker.com/r/apache/tika) | Extracts text from uploaded files, since Solr 9.11 removed its built-in Tika. Already in Hyku's compose files. Reached at `http://tika:9998` unless `SOLR_TIKA_URL` says otherwise. |

Hyku no longer publishes a Solr image. Use the official [`solr`](https://hub.docker.com/_/solr) image in place of
`ghcr.io/samvera/hyku/solr`, whose existing tags stay on Solr 8 (or Solr 9 for `9_*`) and get no updates. That image also
included `security.json` and the configset, so mount them from [solr/](../solr/) if you rely on them, as Hyku's compose
files do.

Nothing else is needed. Remove `-Dsolr.config.lib.enabled`, `-Dsolr.filterCache.class`,
`-Dsolr.queryResultCache.class` and `-Dsolr.documentCache.class` from `SOLR_OPTS`; they no longer do anything.

Without Tika Server, Solr still creates collections and serves searches, but extracting text from
newly uploaded PDF and Office files fails.

## Do you need to reindex?

Yes, fully. Documents indexed under the older field types return wrong results or errors until every
document in the collection is reindexed ([#3355](https://github.com/samvera/hyku/issues/3355)).

## In production: build a new index, then swap

1. Start a new Solr 9 cluster with its own ZooKeeper and the settings above. A shared ZooKeeper
   keeps the old configset, because `solrcloud-upload-configset.sh` never replaces an existing one.
2. Upload `solr/conf` to it with `solrcloud-upload-configset.sh`.
3. Fill it from a one-off process running this version of Hyku, in which the **old** Solr hostname resolves to the
   **new** cluster (for example `hostAliases` on a Kubernetes Job). Reindex jobs write to the Solr URL saved
   on each tenant, so the `index_*` rake tasks would otherwise write to the old cluster. Jobs must
   run inline so that the regular workers don't pick them up:

   ```ruby
   ActiveJob::Base.queue_adapter = :inline
   Account.where(search_only: false).find_each do |account|
     CreateSolrCollectionJob.new.without_account(account.tenant)
     Apartment::Tenant.switch(account.tenant) do
       [ReindexAdminSetsJob, ReindexCollectionsJob, ReindexFileSetsJob, ReindexWorksJob].each(&:perform_now)
       Hyrax::SolrService.commit
     end
   end
   Account.where(search_only: true).find_each do |account|
     CreateSolrCollectionJob.new.without_account(account.tenant, account.full_accounts.map(&:tenant).uniq.join(','))
   end
   ```

4. Swap: point the old hostname at the new cluster, or update `SOLR_URL`, `SOLR_HOST` and each tenant's saved URL:

   ```ruby
   SolrEndpoint.find_each { |e| e.update!(url: e.url.sub('old-host', 'new-host')) }
   ```

Anything saved between steps 3 and 4 is only in the old index, so pause deposits or reindex those items after the swap.
The old cluster is untouched, so rolling back is the same swap in reverse.

Deploy this version with the swap. It also runs against the old index in the meantime, as long as the old
cluster keeps its own configset.

## In development and test

An existing local stack has a Solr 8 configset that Solr 9 can't load. Remove the Solr and ZooKeeper
volumes, then run the Ruby snippet above in a Rails console (`docker compose exec web bundle exec rails c`)
to recreate and fill each tenant's collection:

```bash
docker compose down
docker volume rm hyku_solr hyku_zk hyku_zoo
docker compose up -d
```

## Customized `solr/conf`

Compare yours with this repo's [solr/](../solr/) directory. Solr 9 needs `solr.CaffeineCache` for every cache, no
`<lib>` directives, and a `tikaserver.url` on `/update/extract`.
