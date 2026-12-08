# frozen_string_literal: true
# 우아스쿨존: 보호구역 종류 × 지역 목록 페이지
require_relative 'cat_pages'

module WooaCatSite
  KINDS = {
    '어린이보호구역' => ['all', '어린이보호구역'],
    '초등학교' => ['elementary', '초등학교 어린이보호구역'],
    '유치원' => ['kindergarten', '유치원 어린이보호구역'],
    '어린이집' => ['daycare', '어린이집 어린이보호구역'],
    '특수학교' => ['special', '특수학교 어린이보호구역'],
    '노인' => ['silver', '노인보호구역']
  }.freeze

  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      items = load_items(site, 'zone', 'zone') + load_items(site, 'silverzone', 'silverzone')
      return if items.empty?

      builder = WooaCat::Builder.new(site, items, conf)
      n = builder.build
      site.pages.each do |page|
        sido = page.data['do_name']
        next unless sido && %w[region silverregion].include?(page.data['layout'])

        page.data['catLinks'] = builder.links_for(sido)
      end
      Jekyll.logger.info 'CatGenerator:', "보호구역×지역 페이지 #{n}개"
    end

    private

    def load_items(site, file, url_base)
      path = File.join(site.source, "_rawdata/#{file}.json")
      return [] unless File.exist?(path)

      lots = WooaCat.lot_index(site.source, "_rawdata/#{file}_raw.json")
      silver = file == 'silverzone'
      JSON.parse(File.read(path, encoding: 'utf-8')).reject { |r| r['slug'].to_s.empty? }.map do |r|
        cats = if silver
                 ['노인']
               else
                 ['어린이보호구역'] + r['kind'].to_s.split('+').select { |k| KINDS.key?(k) }
               end
        cctv = r['cctvYn'] == 'Y'
        extra = [cctv ? "CCTV #{r['cctvCount'].to_i.positive? ? "#{r['cctvCount'].to_i}대" : '설치'}" : 'CCTV 없음']
        extra << "제한속도 #{r['speedLimit']}km/h" if silver && r['speedLimit'].to_i.positive?
        extra << "관할 #{r['policeStation']}" unless r['policeStation'].to_s.empty?
        { name: r['zoneName'], url: "/#{url_base}/#{r['slug']}/", cats: cats, sido: r['doShort'], city: r['sigungu'].to_s,
          dong: WooaCat.jibun_dong(lots[[r['lat'].to_s, r['lng'].to_s]], r['addr']), addr: r['addr'],
          phone: '', sub: silver ? '노인보호구역' : r['kind'], extra: extra.join(' · '),
          cctv: cctv, police: r['policeStation'].to_s, ref: r['refDate'].to_s }
      end
    end

    def conf
      {
        slugs: KINDS.to_h { |c, v| [c, v[0]] },
        labels: KINDS.to_h { |c, v| [c, v[1]] },
        title_tail: '위치·CCTV',
        index_title: '지역별 어린이·노인 보호구역 찾기',
        index_lead: '보호구역 종류를 고르면 시도, 시군구, 동네별 위치와 CCTV 설치 여부를 볼 수 있습니다.',
        source: '전국어린이보호구역표준데이터와 노인장애인보호구역 표준데이터 기준입니다. 실제 지정 범위와 단속 장비는 다를 수 있으니 도로의 표지와 노면 표시를 따르세요.',
        stats: method(:stats),
        faq: [
          ['보호구역에서 지켜야 할 것은?', '제한속도를 지키고, 횡단보도 앞에서는 일시정지하며, 주정차 금지 표시가 있는 곳에는 차를 세우지 않습니다.'],
          ['CCTV가 없으면 단속하지 않나요?', '아닙니다. 이동식 단속이나 경찰 단속이 있을 수 있고, 데이터와 실제 설치 현황이 다를 수 있습니다.']
        ]
      }
    end

    def stats(list, _cat)
      lines = []
      cctv = list.count { |i| i[:cctv] }
      lines << "CCTV가 설치된 구역: #{WooaHub.comma(cctv)}곳 (#{(cctv * 100.0 / list.size).round}%)"
      police = WooaHub.tally(list.map { |i| i[:police] })
      lines << "관할 경찰서: #{police.first(3).map { |p, n| "#{p} #{WooaHub.comma(n)}곳" }.join(', ')}" unless police.empty?
      latest = list.map { |i| i[:ref] }.reject(&:empty?).max
      lines << "데이터 기준일(가장 최근): #{latest}" if latest
      %(<ul class="hub-facts">#{lines.map { |l| "<li>#{WooaHub.h(l)}</li>" }.join}</ul>)
    end
  end
end
