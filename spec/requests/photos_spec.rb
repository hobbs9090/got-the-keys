require "rails_helper"

RSpec.describe "Photos", type: :request do
  let(:property) { FactoryBot.create(:property, address_line_1: "10 Willow Lane") }
  let(:owner) { property.user }

  it "requires authentication for the photo management page" do
    get property_photos_path(property)

    expect(response).to redirect_to(new_user_session_path)
  end

  it "prefills the first photo form as the primary image" do
    sign_in owner

    get property_photos_path(property)

    page = Nokogiri::HTML(response.body)
    primary_checkbox = page.at_css('input[type="checkbox"][name="photo[primary]"]')

    expect(response).to have_http_status(:ok)
    expect(primary_checkbox).to be_present
    expect(primary_checkbox["checked"]).to eq("checked")
    expect(page.at_css("label[for=\"#{primary_checkbox['id']}\"]")).to be_present
  end

  it "creates a photo from an uploaded image file" do
    sign_in owner

    expect do
      post property_photos_path(property), params: {
        photo: {
          image_upload: Rack::Test::UploadedFile.new(
            Rails.root.join("spec/fixtures/files/property-upload.jpeg"),
            "image/jpeg"
          ),
          caption: "Front elevation",
          position: 1,
          primary: true
        }
      }
    end.to change(Photo, :count).by(1)

    photo = property.photos.order(:id).last

    expect(response).to redirect_to(property_photos_path(property))
    expect(photo.image_filename).to match(%r{\A/uploads/property_photos/#{property.id}/#{photo.id}/[0-9a-f]{32}\.jpeg\z})
    expect(Rails.root.join("tmp", "uploads", photo.image_filename.delete_prefix("/uploads/"))).to exist
  end

  describe "stored upload paths" do
    let(:upload_root) { Rails.root.join("tmp", "uploads") }
    let(:victim_property) { FactoryBot.create(:property) }
    let(:victim_photo) { FactoryBot.create(:photo, property: victim_property) }
    let(:victim_relative_path) { "property_photos/#{victim_property.id}/#{victim_photo.id}/victim.jpg" }
    let(:victim_file) { upload_root.join(victim_relative_path) }

    before do
      FileUtils.mkdir_p(victim_file.dirname)
      File.binwrite(victim_file, "victim")
    end

    after { FileUtils.rm_rf(upload_root.join("property_photos", victim_property.id.to_s)) }

    it "rejects photos that point at another stored upload" do
      sign_in owner

      expect do
        post property_photos_path(property), params: {
          photo: { image_filename: "/uploads/#{victim_relative_path}", caption: "Copied", position: 1 }
        }
      end.not_to change(Photo, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "never deletes a file outside the photo's own upload folder" do
      foreign_photo = FactoryBot.create(:photo, property:, image_filename: "/uploads/#{victim_relative_path}")
      sign_in owner

      delete property_photo_path(property, foreign_photo)

      expect(Photo.exists?(foreign_photo.id)).to be(false)
      expect(victim_file).to exist
    end

    it "purges resized variants when a photo is deleted" do
      photo = FactoryBot.create(:photo, property:)
      variant = upload_root.join("photo_cache", "#{photo.id}-w400.jpg")
      FileUtils.mkdir_p(variant.dirname)
      File.binwrite(variant, "variant")
      sign_in owner

      delete property_photo_path(property, photo)

      expect(variant).not_to exist
    end
  end
end
