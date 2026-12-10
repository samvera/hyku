# frozen_string_literal: true

module Hyku
  # The earliest day a set of date values allows, as an ISO 8601 date, for a
  # string Solr field that has to sort works chronologically.
  module DateSortKey
    module_function

    # Ruby's strptime accepts a full or abbreviated name for either %b or %B.
    MONTH_NAME_FORMATS = ['%d-%b-%Y', '%d %b %Y', '%b %d, %Y', '%b %Y', '%b-%Y'].freeze
    ORDINAL_DAY = /\b(\d{1,2})(?:st|nd|rd|th)\b/i
    YEAR_FIRST = %r{\A(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T\s]\d{1,2}:\d{2}(?::\d{2})?)?\z}
    SEASON_NAME = 'spring|summer|fall|autumn|winter'
    SEASON = /\A(?:(?:ca\.?|circa|c\.)\s*)?(#{SEASON_NAME})[\s,-]+(\d{4})[?~%]?\z/i
    SEASON_MONTHS = { 'spring' => 3, 'summer' => 6, 'fall' => 9, 'autumn' => 9, 'winter' => 12 }.freeze
    LIST_SEPARATORS = [/\s*;\s*/, /\s*,\s*/].freeze
    MONTH_OR_DAY = /\d|\b(?:#{Hyku::DateRangeYears::MONTH_NAME}|#{SEASON_NAME})\b/i
    ABBREVIATION_PERIOD = /\b(sep)t?\.?(?=[\s-])|\b([a-z]{3})\.(?=[\s-])/i

    # The field sorts as text, which orders ISO 8601 dates correctly only for
    # four-digit years of the common era.
    SORTABLE_YEARS = (1..9999)

    def call(*values)
      earliest_of(values.flatten)&.iso8601
    end

    # A value it cannot read is skipped only when it names no year, or only a
    # later one, so it cannot be earlier than the dates it did read.
    def earliest_of(values)
      read, unread = values.map { |value| [value, earliest_day(value)] }.partition { |_, day| day && SORTABLE_YEARS.cover?(day.year) }
      earliest = read.map(&:last).min
      return unless earliest

      earliest if unread.none? { |value, _| Hyku::DateRangeYears.years_in(value).any? { |year| year <= earliest.year } }
    end

    # Sets the field to the sort key of the values, or of the field's own value
    # when there are none (a profile may index another property into it), and
    # removes the field when neither holds a readable date, so the work sorts last.
    def write(solr_doc, field, values)
      sort_key = call(Array(values).compact_blank.presence || solr_doc[field])
      sort_key ? solr_doc[field] = sort_key : solr_doc.delete(field)
      solr_doc
    end

    def earliest_day(value)
      return value.to_date if value.is_a?(Date) || value.is_a?(Time)

      text = value.to_s.strip
      return if text.empty?

      edtf_day(text) || year_first_day(text) || month_name_day(text) || season_day(text) ||
        list_day(text) || first_day_of_year(text)
    end

    def edtf_day(text)
      edtf = Date.edtf(text)
      day = edtf.is_a?(Date) ? edtf : edtf.try(:min)
      day.to_date if day.respond_to?(:to_date)
    rescue StandardError
      nil
    end

    def year_first_day(text)
      match = text.match(YEAR_FIRST)
      Date.new(*match.captures.map(&:to_i)) if match
    rescue Date::Error
      nil
    end

    # Only a format that reads the whole value, so a list is left to list_day,
    # and only a year of three or more digits, because %Y also takes "04" as the
    # year 4.
    def month_name_day(text)
      text = text.gsub(ORDINAL_DAY, '\1').gsub(ABBREVIATION_PERIOD) { Regexp.last_match(1) || Regexp.last_match(2) }
      MONTH_NAME_FORMATS.each do |format|
        parts = Date._strptime(text, format)
        next if parts.nil? || parts.key?(:leftover) || parts[:year].to_i < 100

        return Date.new(parts[:year], parts[:mon], parts[:mday] || 1)
      rescue Date::Error
        next
      end
      nil
    end

    def season_day(text)
      match = text.match(SEASON)
      Date.new(match[2].to_i, SEASON_MONTHS[match[1].downcase]) if match
    end

    # A semicolon list is split only at its semicolons, because its dates may
    # have commas of their own ("July 22, 2004").
    def list_day(text)
      parts = LIST_SEPARATORS.map { |separator| text.split(separator) }.find { |split| split.length > 1 }
      earliest_of(parts) if parts
    end

    # Only for a value with nothing in it but years, such as "ca. 1960": a month,
    # season or day it could not read means the first of the year would misplace it.
    def first_day_of_year(text)
      return if text.gsub(/\d{3,4}/, '').match?(MONTH_OR_DAY)

      year = Hyku::DateRangeYears.years_in(text).min
      Date.new(year) if year
    end
  end
end
