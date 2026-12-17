# frozen_string_literal: true

require "jekyll-seo-tag"
require "uri"

# Reuse the theme's SEO tags, including its canonical URLs and social cards.
# Adjust only the JSON-LD graph, keeping a single WebSite on the homepage.
class MakerSeoTag < Jekyll::SeoTag
  class MetadataDrop < Jekyll::SeoTag::Drop
    def json_ld
      data = super.to_h.compact
      # Jekyll copies social image alt text into an unsupported schema field.
      image = data["image"]
      if image.is_a?(Hash)
        image["@type"] = "ImageObject"
        image["description"] = image.delete("alt") if image.key?("alt")
      end

      return data unless %w[WebSite ProfilePage].include?(type)

      person = data.fetch("author")
      person["@id"] = "#{person.fetch('url')}#bruce"
      person["alternateName"] = site["author"]["alternate_names"]
      person["sameAs"] = data.delete("sameAs")
      if type == "WebSite"
        data["alternateName"] = site["channel_name"]
      elsif type == "ProfilePage"
        person["image"] = URI.join(canonical_url, site["avatar"]).to_s
        data["mainEntity"] = person
        data["author"] = { "@id" => person.fetch("@id") }
      end
      data
    end
  end

  private

  def drop
    MetadataDrop.new(@text, context)
  end
end

Liquid::Template.register_tag("maker_seo", MakerSeoTag)
