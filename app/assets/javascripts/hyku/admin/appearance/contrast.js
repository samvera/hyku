// Warns, without blocking a save, when a text color is hard to read on its background
$(document).on('turbolinks:load', function() {
  var MINIMUM_RATIO = 4.5; // WCAG AA for normal text
  var warnings = $('.defaultable-colors .contrast-warning');

  if (!warnings.length) { return; }

  function luminance(hex) {
    var channels = hex.slice(1).match(/../g).map(function(pair) {
      var channel = parseInt(pair, 16) / 255;
      return channel <= 0.03928 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
    });
    return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2];
  }

  function contrast(one, two) {
    var values = [luminance(one), luminance(two)];
    return (Math.max.apply(null, values) + 0.05) / (Math.min.apply(null, values) + 0.05);
  }

  function colorOf(name) {
    return $("input[name='admin_appearance[" + name + "]']").val();
  }

  function updateWarnings() {
    warnings.each(function() {
      var warning = $(this);
      var background = warning.data('background');
      var textColor = colorOf(warning.data('color'));
      var backgroundColor = background.charAt(0) === '#' ? background : colorOf(background);

      if (!textColor || !backgroundColor) { return; }

      var ratio = contrast(textColor, backgroundColor);
      // Rounded down, so a failing 4.49 never reads as 4.5
      var shown = (Math.floor(ratio * 10) / 10).toFixed(1);
      var text = ratio < MINIMUM_RATIO ? warning.data('message').replace('__RATIO__', shown) : '';

      if (warning.text() !== text) { warning.text(text); }
    });
  }

  // The Restore Default and Apply buttons set colors without firing a change event. Their own click
  // handlers run before this one, because the click reaches the button before the form.
  warnings.closest('form').on('input change click', updateWarnings);
  updateWarnings();
});
