require "rails_helper"

RSpec.describe "Upload path safety" do
  let(:property) { create(:property) }

  it "rejects traversal in stored photo and floor-plan paths" do
    photo = build(:photo, property:, image_filename: "/uploads/property_photos/../../Gemfile")
    floor_plan = build(:floor_plan, property:, floor_plans: "/uploads/property_floor_plans/../../Gemfile")

    expect(photo).not_to be_valid
    expect(photo.errors[:image_filename]).to be_present
    expect(floor_plan).not_to be_valid
    expect(floor_plan.errors[:floor_plans]).to be_present
  end

  it "does not delete an escaped file when a photo record is already corrupted" do
    target = Rails.root.join("tmp", "escaped-photo-target.txt")
    File.binwrite(target, "keep-me")
    photo = create(:photo, property:)
    photo.update_column(:image_filename, "/uploads/property_photos/../../escaped-photo-target.txt")

    photo.destroy!

    expect(target).to exist
  ensure
    FileUtils.rm_f(target) if target
  end

  it "does not delete an escaped file when a floor-plan record is already corrupted" do
    target = Rails.root.join("tmp", "escaped-floor-plan-target.txt")
    File.binwrite(target, "keep-me")
    floor_plan = create(:floor_plan, property:)
    floor_plan.update_column(:floor_plans, "/uploads/property_floor_plans/../../escaped-floor-plan-target.txt")

    floor_plan.destroy!

    expect(target).to exist
  ensure
    FileUtils.rm_f(target) if target
  end
end
