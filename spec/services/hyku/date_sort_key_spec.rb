# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Hyku::DateSortKey do
  describe '.call' do
    it 'gives a full date as ISO 8601' do
      expect(described_class.call('1954-01-14')).to eq '1954-01-14'
    end

    it 'gives a year or a year and month its first day' do
      expect(described_class.call('1911')).to eq '1911-01-01'
      expect(described_class.call('1962-11')).to eq '1962-11-01'
    end

    it 'reads a day-first date with a month name' do
      expect(described_class.call('22-Jul-2004')).to eq '2004-07-22'
    end

    it 'reads a month-name date' do
      expect(described_class.call('July 22, 2004')).to eq '2004-07-22'
    end

    it 'reads past an ordinal day and an abbreviation with a period' do
      expect(described_class.call('3rd March 2006', 'Sept. 5, 1990')).to eq '1990-09-05'
      expect(described_class.call('3rd March 2006')).to eq '2006-03-03'
      expect(described_class.call('July 22nd, 2004')).to eq '2004-07-22'
    end

    it 'reads an abbreviated month before a hyphen' do
      expect(described_class.call('22-Sept-2004')).to eq '2004-09-22'
      expect(described_class.call('22-Sept.-2004')).to eq '2004-09-22'
      expect(described_class.call('Jan.-2004')).to eq '2004-01-01'
    end

    it 'reads a year-first numeric date, with or without a time' do
      expect(described_class.call('2004/07/22')).to eq '2004-07-22'
      expect(described_class.call('2004-07-22 10:00')).to eq '2004-07-22'
    end

    it 'gives a month-name month and year its first day' do
      expect(described_class.call('May 1990')).to eq '1990-05-01'
      expect(described_class.call('Jul-2004')).to eq '2004-07-01'
    end

    it 'does not read a two-digit year as a year of the first century' do
      expect(described_class.call('22-Jul-04', 'Jul 4, 76')).to be_nil
    end

    it 'gives the earliest date of a list written in one value' do
      expect(described_class.call('5 May 1990; 1 Jan 1980')).to eq '1980-01-01'
      expect(described_class.call('July 1990, June 1980')).to eq '1980-06-01'
      expect(described_class.call('July 22, 2004; June 1, 1980')).to eq '1980-06-01'
      expect(described_class.call('2004/07/22; 1980/06/01', '2004-07-22, 1980-06-01')).to eq '1980-06-01'
    end

    it 'treats the items of a list as it treats several dates' do
      expect(described_class.call('1926-01-29; 1/1/1944')).to eq '1926-01-29'
      expect(described_class.call('1926-01-29; n.d.')).to eq '1926-01-29'
      expect(described_class.call('1926-01-29; 1/1/1920')).to be_nil
    end

    it 'gives an interval its earliest day' do
      expect(described_class.call('1940/1950')).to eq '1940-01-01'
    end

    it 'gives a season its first month' do
      expect(described_class.call('Spring 1960')).to eq '1960-03-01'
    end

    it 'reads a hyphenated or qualified season' do
      expect(described_class.call('Spring-1960')).to eq '1960-03-01'
      expect(described_class.call('Spring 1960?')).to eq '1960-03-01'
      expect(described_class.call('ca. Spring 1960')).to eq '1960-03-01'
    end

    it 'gives nothing for a season it cannot read, rather than the first of the year' do
      expect(described_class.call('Spring 1960 or later')).to be_nil
    end

    it 'gives a value with only a year in it the first day of that year' do
      expect(described_class.call('ca. 1960')).to eq '1960-01-01'
    end

    it 'gives nothing for a date it can read only the year of, rather than misplace it within the year' do
      expect(described_class.call('1/29/1926', 'Monday, July 22, 2004')).to be_nil
    end

    it 'gives the earliest of several dates' do
      expect(described_class.call(['22-Jul-1944', '1926-01-29'])).to eq '1926-01-29'
    end

    it 'gives the earliest of several dates past one it can place only in a later year, or not at all' do
      expect(described_class.call(['1/1/1944', '1926-01-29'])).to eq '1926-01-29'
      expect(described_class.call(['n.d.', '1926-01-29'])).to eq '1926-01-29'
    end

    it 'gives nothing for a year outside 1 to 9999, which would sort out of order as text' do
      expect(described_class.call('-0500', '-0100')).to be_nil
      expect(described_class.call('May 19901')).to be_nil
      expect(described_class.call(['May 19901', '1991-01-01'])).to eq '1991-01-01'
    end

    it 'gives nothing when a date it can place only by year may be the earliest' do
      expect(described_class.call(['1/1/1920', '1926-01-29'])).to be_nil
      expect(described_class.call(['1/29/1926', '1926-03-01'])).to be_nil
    end

    it 'gives nothing for an undated value' do
      expect(described_class.call('n.d.', nil, '')).to be_nil
    end

    it 'sorts dates written in different forms chronologically' do
      keys = ['22-Jul-2004', '2004/07/01', '1926-01-29', '2004', 'Spring 2004'].map { |value| described_class.call(value) }

      expect(keys.sort).to eq ['1926-01-29', '2004-01-01', '2004-03-01', '2004-07-01', '2004-07-22']
    end
  end

  describe '.write' do
    let(:field) { 'date_created_ssi' }

    it 'sets the field to the sort key of the values' do
      expect(described_class.write({}, field, ['22-Jul-2004'])).to eq(field => '2004-07-22')
    end

    it 'reads the value already in the field when there are no values' do
      expect(described_class.write({ field => '23-Jan-1998' }, field, [])).to eq(field => '1998-01-23')
    end

    it 'removes the field when nothing in it or the values is a date' do
      expect(described_class.write({ field => 'undated' }, field, nil)).to eq({})
    end
  end
end
