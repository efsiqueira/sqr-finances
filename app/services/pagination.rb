# frozen_string_literal: true

class Pagination
  DEFAULT_PER_PAGE = 25

  attr_reader :page, :per_page, :total_count, :records

  def initialize(scope, page: 1, per_page: DEFAULT_PER_PAGE)
    @per_page = (per_page.presence || DEFAULT_PER_PAGE).to_i
    @per_page = DEFAULT_PER_PAGE if @per_page <= 0
    @page = [ page.to_i, 1 ].max

    if scope.respond_to?(:count) && !scope.is_a?(Array)
      @total_count = scope.count
      offset = (@page - 1) * @per_page
      @records = scope.offset(offset).limit(@per_page)
    else
      array = scope.to_a
      @total_count = array.size
      offset = (@page - 1) * @per_page
      @records = array[offset, @per_page] || []
    end
  end

  def total_pages
    return 1 if @total_count.zero?

    (@total_count.to_f / @per_page).ceil
  end

  def first_page?
    @page == 1
  end

  def last_page?
    @page >= total_pages
  end

  def prev_page
    first_page? ? nil : @page - 1
  end

  def next_page
    last_page? ? nil : @page + 1
  end

  def from_record
    return 0 if @total_count.zero?

    ((@page - 1) * @per_page) + 1
  end

  def to_record
    [ (@page * @per_page), @total_count ].min
  end

  delegate :each, :map, :any?, :empty?, :size, :to_a, to: :records
end
