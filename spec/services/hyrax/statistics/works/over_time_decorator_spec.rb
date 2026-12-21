# frozen_string_literal: true

RSpec.describe Hyrax::Statistics::Works::OverTime, type: :decorator do
  describe "#points" do
    let(:x_min) { Time.zone.parse("2026-03-01 00:00:00") }
    let(:x_max) { x_min + 2.days }
    let(:subject_instance) do
      described_class.new(
        delta_x: 1,
        x_min: x_min,
        x_max: x_max,
        x_output: ->(x) { x.to_date.to_s }
      )
    end

    it "is being decorated" do
      expect(subject_instance.method(:points).source_location.first).to end_with("over_time_decorator.rb")
    end

    context "when running valkyrie without wings", :clean_repo do
      def solr_work(id, created, model: 'GenericWork')
        { id:, has_model_ssim: [model], system_create_dtsi: created }
      end

      before do
        allow(Hyrax.config).to receive(:use_valkyrie?).and_return(true)
        allow(Hyrax.config).to receive(:disable_wings).and_return(true)

        docs = Array.new(12) { |i| solr_work("day-one-#{i}", "2026-03-01T12:00:00Z") }
        docs << solr_work("on-the-boundary", "2026-03-02T00:00:00Z")
        docs << solr_work("day-two", "2026-03-02T12:00:00Z", model: 'Image')
        docs << solr_work("too-early", "2026-02-28T12:00:00Z")
        docs << solr_work("too-late", "2026-03-03T12:00:00Z")
        docs << solr_work("not-a-work", "2026-03-01T12:00:00Z", model: 'Collection')
        Hyrax::SolrService.add(docs)
      end

      after { Hyrax::SolrService.wipe! }

      it "counts every work created so far, past Solr's default of 10 rows" do
        expect(subject_instance.points.to_a).to eq([["2026-03-01", 0], ["2026-03-02", 13], ["2026-03-03", 14]])
      end

      context "when the window ends between two points" do
        let(:x_max) { (x_min + 1.day).end_of_day }

        it "leaves out works created after the last point" do
          expect(subject_instance.points.to_a).to eq([["2026-03-01", 0], ["2026-03-02", 13]])
        end
      end

      context "when the window is a single point" do
        let(:x_max) { x_min }

        it "returns that point" do
          expect(subject_instance.points.to_a).to eq([["2026-03-01", 0]])
        end
      end

      context "when the window is empty" do
        let(:x_max) { x_min - 1.day }

        it "returns no points" do
          expect(subject_instance.points.to_a).to eq([])
        end
      end

      it "makes one Solr request and loads no works" do
        expect(Hyrax::SolrService).to receive(:query_result).once.and_call_original
        expect(Hyrax.query_service).not_to receive(:find_many_by_ids)

        subject_instance.points.to_a
      end
    end
  end
end
