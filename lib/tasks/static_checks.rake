# coding: utf-8
require 'nokogiri'
require 'html-proofer'

module DiagnoseResponse
  def response_handler(response, url, filenames)
    warn "Invalid response body: #{url}" unless response.body.valid_encoding?
    super
  end
end

HTMLProofer::UrlValidator::External.prepend(DiagnoseResponse)

namespace :static_checks do
  def should_not_run_external_url_checks?
    ENV['RUN_EXTERNAL_CHECKS'].nil? || ENV['RUN_EXTERNAL_CHECKS'] == 'false'
  end

  options = {
      :disable_external     => should_not_run_external_url_checks?,
      :ignore_urls          => [/http(s?):\/\/(www\.)?(localhost|github|blogs\.oracle|etsy|.*openjdk|.*\.stackexchange|askubuntu|gartner|linkedin|twitter|www.netspi|.*hashnode|papers\.ssrn|wired|forbes|medium|hub\.docker|kubernetes\.io|gauge\.org|noris\.de|wiki\.alpinelinux\.org|puppetlabs\.com|itrevolution\.com|docs\.redhat\.com|projects\.eclipse\.org|amazon)/],
      :ignore_status_codes  => [503],
      :allow_hash_href      => true,
      :allow_missing_href   => true,
      :check_external_hash  => true,
      :validation           => {
          :report_invalid_tags  => false,
          :report_script_embeds => false,
          :report_missing_names => false,
      },
      :typhoeus => {
          :followlocation => true,
          :connecttimeout => 1000,
      },
      :ignore_missing_alt   => true,
      :log_level            => :debug
  }

  task :html_proofer do
    STDERR.puts "WARNING: Not checking outbound links. Set environment variable: " +
                    "RUN_EXTERNAL_CHECKS to 'true' to run them" if should_not_run_external_url_checks?

    puts "\nRunning link checks, html format and verifying that it can be hosted in a subdirectory (relative links):"
    Dir.mktmpdir do |tmpdir|
      cp_r 'build/', File.join(tmpdir, 'subdir')

      cd tmpdir do
        HTMLProofer.check_directory('.', options).run
      end
    end
  end

  task :all => [:html_proofer]
end

desc "Build the website"
task :build do
  sh("bundle exec middleman build --verbose")
  Rake::Task['static_checks:all'].invoke
  task :all => [:build, :html_proofer]
end

task publish: [:clean, :build] do
  if ENV['AWS_BUCKET']
    sh('bundle exec middleman s3_sync --build --verbose')
  else
    puts "WARNING: Not pushing to S3, since AWS_BUCKET is not set"
  end
end

Rake::Task[:publish].prerequisites.unshift "clobber"
