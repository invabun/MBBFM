# frozen_string_literal: true

require "jekyll-seo-tag"
require "uri"

# Extend the existing SEO graph only for the home and profile pages. Keep
# one WebSite node and identify the same author on both pages.
class MakerIdentityTag < Jekyll::SeoTag
  class IdentityDrop < Jekyll::SeoTag::Drop
    def json_ld
      data = super.to_h.compact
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
    IdentityDrop.new(@text, context)
  end
end

Liquid::Template.register_tag("maker_identity", MakerIdentityTag)
