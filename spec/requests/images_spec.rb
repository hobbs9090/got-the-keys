require "rails_helper"

RSpec.describe "Images", type: :request do
  let(:property) { create(:property) }

  it "serves uploaded property photos inline" do
    photo = create(:photo, property:, image_filename: "/uploads/property_photos/#{property.id}/123/front.jpeg")
    image_path = Rails.root.join("tmp", "uploads", "property_photos", property.id.to_s, "123", "front.jpeg")
    FileUtils.mkdir_p(image_path.dirname)
    File.binwrite(image_path, "jpeg-bytes")

    get photo_image_path(photo)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/jpeg")
    expect(response.headers["Cache-Control"]).to include("public")
    expect(response.body).to eq("jpeg-bytes")
  ensure
    FileUtils.rm_rf(Rails.root.join("tmp", "uploads", "property_photos", property.id.to_s))
  end

  it "does not serve bundled asset photos by database id" do
    photo = create(:photo, property:, image_filename: "properties/property_18_cedar_road_hero.webp")

    get photo_image_path(photo)

    expect(response).to have_http_status(:not_found)
  end

  it "returns 404 for a path that escapes the upload root" do
    photo = create(:photo, property:, image_filename: "/uploads/property_photos/#{property.id}/123/front.jpeg")

    # Manipulate image_filename at the model level to simulate a traversal attempt.
    # The confinement guard should reject the resolved path.
    allow_any_instance_of(Photo).to receive(:image_filename).and_return(
      "/uploads/property_photos/../../etc/passwd"
    )

    get photo_image_path(photo)

    expect(response).to have_http_status(:not_found)
  end

  it "does not expose photos belonging to draft properties" do
    draft_property = create(:property, :draft)
    photo = create(:photo, property: draft_property, image_filename: "/uploads/property_photos/#{draft_property.id}/123/front.jpeg")
    image_path = Rails.root.join("tmp", "uploads", "property_photos", draft_property.id.to_s, "123", "front.jpeg")
    FileUtils.mkdir_p(image_path.dirname)
    File.binwrite(image_path, "private-jpeg-bytes")

    get photo_image_path(photo)

    expect(response).to have_http_status(:not_found)
  ensure
    FileUtils.rm_rf(Rails.root.join("tmp", "uploads", "property_photos", draft_property.id.to_s)) if draft_property
  end

  it "allows the owner to view a draft property photo" do
    draft_property = create(:property, :draft)
    photo = create(:photo, property: draft_property, image_filename: "/uploads/property_photos/#{draft_property.id}/123/front.jpeg")
    image_path = Rails.root.join("tmp", "uploads", "property_photos", draft_property.id.to_s, "123", "front.jpeg")
    FileUtils.mkdir_p(image_path.dirname)
    File.binwrite(image_path, "private-jpeg-bytes")
    sign_in draft_property.user

    get photo_image_path(photo)

    expect(response).to have_http_status(:ok)
    expect(response.body).to eq("private-jpeg-bytes")
  ensure
    FileUtils.rm_rf(Rails.root.join("tmp", "uploads", "property_photos", draft_property.id.to_s)) if draft_property
  end
end
