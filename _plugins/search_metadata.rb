# frozen_string_literal: true

require "open3"
require "time"

module MakerSearch
  # Read the history once. A fresh checkout's file times and Jekyll's default
  # collection dates both reflect the build, not when the content changed.
  def self.history(source)
    output, status = Open3.capture2("git", "-C", source, "-c", "core.quotepath=false",
      "log", "--format=@%cI", "--name-only", "--diff-filter=AM", "--",
      "_posts", "_tabs", "_data", "_includes", "index.html", "before-you-pay", "en", "youtube")
    return {} unless status.success?

    stamp = nil
    changes = {}
    output.each_line(chomp: true) do |line|
      next if line.empty?
      if line.start_with?("@")
        stamp = Time.iso8601(line.delete_prefix("@"))
      else
        (changes[line] ||= []) << stamp
      end
    end
    changes
  end

  def self.archive(page, entries, name)
    months = entries.map(&:date).minmax.map { |date| date.strftime("%Y 年 %-m 月") }.uniq
    sample = entries.first(2).map { |post| "《#{post.data['title'].to_s.strip}》" }.join("、")
    page.data["description"] = "#{name}收录了 Bruce 在 #{months.join('至 ')}写的 #{entries.size} 篇日志，包括#{sample}。"
    page.data["seo"] = { "type" => "CollectionPage" }
    page.data["image"] ||= "/assets/maker/share-bruce.jpg"
  end
end

Jekyll::Hooks.register :site, :pre_render do |site|
  changes = MakerSearch.history(site.source)
  latest = ->(*paths) { paths.filter_map { |path| changes[path]&.first }.max }
  site.posts.docs.each do |post|
    revisions = changes[post.relative_path]
    # Preserve the original Blogger date for articles imported only once.
    post.data["last_modified_at"] ||= revisions.first if revisions && revisions.size > 1
  end

  last_post = site.posts.docs.map(&:date).max
  last_guide = latest.call("_data/warnings.yml", "_data/guide_lookup.yml")
  last_pick = latest.call("_data/maker.yml", "_includes/maker-card.html")
  sections = {
    "home" => [last_pick, last_post],
    "videos" => [last_pick, latest.call("_data/youtube.yml")],
    "safety" => [last_guide],
    "blog" => [last_post], "archives" => [last_post], "tags" => [last_post]
  }
  site.collections.fetch("tabs").docs.each do |tab|
    tab.data["date"] = changes[tab.relative_path].last if changes.key?(tab.relative_path)
  end
  (site.collections.fetch("tabs").docs + site.pages).each do |page|
    next unless page.data["layout"] == "maker"

    if page.is_a?(Jekyll::Page) && page.pager && page.pager.page > 1
      entries = page.pager.posts
      page.data["title"] = "Bruce 的博客 · #{entries.first.date.strftime('%Y 年 %-m 月')}"
      MakerSearch.archive(page, entries, "本页")
    elsif page.is_a?(Jekyll::Archives::Archive) && !page.posts.empty?
      page.data["title_category"] = "博客标签"
      MakerSearch.archive(page, page.posts, "「#{page.title}」标签下")
    elsif page.data["case_id"]
      # The two language pages share their checks and sources. Adding another
      # case to the YAML or editing its template need not change this pair.
      path = "before-you-pay/#{page.data.fetch('case_id')}/index.html"
      page.data["last_modified_at"] ||= latest.call(path, "en/#{path}")
    else
      panel = page.data["panel"]
      stamp = latest.call(page.relative_path, "_includes/maker-#{panel}.html")
      page.data["last_modified_at"] ||= [stamp, *sections[panel]].compact.max
    end
  end
end
