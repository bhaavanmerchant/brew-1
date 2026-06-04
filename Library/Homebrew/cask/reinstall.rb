# typed: strict
# frozen_string_literal: true

require "utils/output"

module Cask
  class Reinstall
    extend ::Utils::Output::Mixin

    sig {
      params(
        casks: ::Cask::Cask, verbose: T::Boolean, force: T::Boolean, skip_cask_deps: T::Boolean, binaries: T::Boolean,
        require_sha: T::Boolean, quarantine: T::Boolean, zap: T::Boolean, skip_prefetch: T::Boolean,
        fetch_pool: T.nilable(Homebrew::FetchPool)
      ).void
    }
    def self.reinstall_casks(
      *casks,
      verbose: false,
      force: false,
      skip_cask_deps: false,
      binaries: false,
      require_sha: false,
      quarantine: false,
      zap: false,
      skip_prefetch: false,
      fetch_pool: nil
    )
      require "cask/installer"

      quarantine = true if quarantine.nil?
      created_fetch_pool = T.let(false, T::Boolean)
      if fetch_pool.nil?
        if skip_prefetch
          fetch_pool = Homebrew.default_fetch_pool
        else
          fetch_pool = Homebrew::FetchPool.new(pour: true)
          created_fetch_pool = true
        end
      end

      cask_installers = T.let([], T::Array[Installer])
      begin
        cask_installers = casks.map do |cask|
          Installer.new(
            cask,
            binaries:,
            verbose:,
            force:,
            skip_cask_deps:,
            require_sha:,
            reinstall:      true,
            quarantine:,
            zap:,
            fetch_pool:,
            defer_fetch:    true,
          )
        end

        unless skip_prefetch
          cask_installers.each(&:prelude)

          oh1 "Fetching downloads for: #{casks.map { |cask| Formatter.identifier(cask.full_name) }.to_sentence}",
              truncate: false
          cask_installers.each(&:enqueue_downloads)
          fetch_pool.fetch
        end
      ensure
        fetch_pool.shutdown if created_fetch_pool
      end

      exit 1 if Homebrew.failed?

      caught_exceptions = []

      cask_installers.each do |installer|
        installer.install
      rescue => e
        caught_exceptions << e
        next
      end

      return if caught_exceptions.empty?

      raise MultipleCaskErrors, caught_exceptions if caught_exceptions.count > 1

      raise caught_exceptions.fetch(0)
    end
  end
end
