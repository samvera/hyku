(function () {
  var facetLink = '.more_facets a[data-blacklight-modal~="trigger"]';
  var facetShow;
  var opener;

  $(document).on('show.bs.modal', '#blacklight-modal', function (event) {
    // Blacklight reuses this dialog for errors and other search actions.
    facetShow = $(this).find('.facet-extended-list').length ? event : null;
    opener = facetShow && $(document.activeElement).is(facetLink) ? document.activeElement : null;
  });

  $(document).on('hidden.bs.modal', '#blacklight-modal', function () {
    if (opener && (document.activeElement === document.body || this.contains(document.activeElement))) {
      opener.focus({ preventScroll: true });
    }
    facetShow = null;
    opener = null;
  });

  $(document).on('turbolinks:before-cache', function () {
    if (!facetShow || facetShow.isDefaultPrevented()) return;
    var modal = $(facetShow.target);

    // Turbolinks clones markup without handlers. Complete Bootstrap 4's
    // transitions synchronously so hide restores the scrollbar before cloning.
    if (opener) opener.setAttribute('data-restore-facet-focus', '');
    var backdrop = $('body > .modal-backdrop').last();
    backdrop.trigger('transitionend');
    modal.find('.modal-dialog').trigger('transitionend');
    modal.modal('hide').trigger('transitionend');
    backdrop.trigger('transitionend');
  });

  $(document).on('turbolinks:load', function () {
    facetShow = null;
    opener = null;
    // Let the browser handle new tabs before Blacklight's delegated click.
    $(facetLink).off('click.hykuFacet').on('click.hykuFacet', function (event) {
      if (event.ctrlKey || event.metaKey) event.stopPropagation();
    });

    var link = document.querySelector('[data-restore-facet-focus]');
    if (!link) return;

    link.removeAttribute('data-restore-facet-focus');
    link.focus({ preventScroll: true });
  });
})();
