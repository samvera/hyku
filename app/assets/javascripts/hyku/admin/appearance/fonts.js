// Fonts form
Blacklight.onLoad(function() {
  if($("#admin_appearance_body_font").length > 0) {
    var fontOptions = {lookahead: 20, systemFonts: $("#admin_appearance_body_font").data('system-fonts')};
    $("#admin_appearance_body_font").fontselect(fontOptions);
    $("#admin_appearance_headline_font").fontselect(fontOptions);
  }

  $('div.defaultable-fonts a.restore-default-font').click(function(e) {
    e.preventDefault();
    var defaultTarget = $(e.target).data('default-target');
    var input         = $("input[name='admin_appearance["+ defaultTarget +"]']");
    var defaultValue  = input.data('default-value').replace(';', '');

    input.data('fontselect').select(defaultValue);
  });

  $('.card-footer a.restore-all-default-fonts').click(function(e) {
    e.preventDefault();

    var allFontInputs = $('input.font-fields');

    allFontInputs.each(function() {
      var defaultValue = $(this).data('default-value').replace(';', '');

      $(this).data('fontselect').select(defaultValue);
    });
  });
});
