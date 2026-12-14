# frozen_string_literal: true

# Blogger reused these slugs. Keep the 29 pages actually served on 2026-12-14
# at their established URLs. Give the other imports a stable dated address.
# Never select a winner by render order or disturb an explicit permalink.
legacy = {
  "1" => "2016-04-05",
  "2" => "2016-07-13",
  "2014" => "2015-01-01",
  "3d" => "2018-06-17",
  "blog-post" => "2024-05-25",
  "blog-post_10" => "2013-11-10",
  "blog-post_11" => "2016-09-11",
  "blog-post_12" => "2017-05-12",
  "blog-post_13" => "2015-12-13",
  "blog-post_16" => "2015-06-25",
  "blog-post_17" => "2013-10-17",
  "blog-post_18" => "2018-02-18",
  "blog-post_20" => "2018-07-20",
  "blog-post_21" => "2018-02-21",
  "blog-post_22" => "2018-02-22",
  "blog-post_23" => "2018-02-23",
  "blog-post_24" => "2018-02-24",
  "blog-post_25" => "2018-02-25",
  "blog-post_26" => "2018-02-26",
  "blog-post_27" => "2018-02-27",
  "blog-post_28" => "2018-02-28",
  "blog-post_29" => "2018-08-29",
  "blog-post_3" => "2015-01-03",
  "blog-post_30" => "2015-10-30",
  "blog-post_31" => "2018-03-31",
  "blog-post_4" => "2013-07-04",
  "blog-post_7" => "2013-11-07",
  "blog-post_9" => "2014-11-09",
  "google-adsense" => "2014-04-27",
}.freeze

Jekyll::Hooks.register :site, :post_read do |site|
  site.posts.docs.each do |post|
    next unless post.permalink == "/posts/:title/"

    key = File.basename(post.path, ".md")
    parts = key.match(/\A(\d{4}-\d{2}-\d{2})-(.+)\z/)
    next unless parts && legacy.key?(parts[2])
    next if legacy.fetch(parts[2]) == parts[1]

    post.data["permalink"] = "/posts/#{key}/"
  end
end
