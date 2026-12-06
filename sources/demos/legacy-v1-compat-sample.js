// 猿视频 YSP-v2 兼容旧版安卓（lib-model v1）JS 模块演示脚本
// 用途：展示旧版 19 个同步接口如何通过 YSP 兼容垫片（legacyJsV1）平滑迁移，绝不包含任何私服或侵权内容。

/**
 * 声明旧版模块元信息（供兼容垫片提取源 ID、名称与能力配置）
 */
function getModuleConfig() {
  return JSON.stringify({
    mid: 'demo.legacy.v1.compat',
    moduleName: '旧版协议兼容示例（v1 垫片）',
    version: '1.0.0',
    author: 'yuansp',
    shortInfo: '纯本地构造的合法开源测试数据，用于验证 legacyJsV1 兼容引擎运行效果。',
    hasSearch: true,
    hasCreatorPage: false
  });
}

/**
 * 旧版初始化钩子：在 YSP-v2 中由宿主环境传入配置字典并初始化
 */
function initModel(initJson) {
  return JSON.stringify({ ok: true, msg: 'legacyJsV1 兼容垫片初始化完成' });
}

/**
 * 旧版通用列表接口：返回兼容老协议字段的演示条目（videoId / info / durationStr 等）
 */
function getCommonList(pageIndex, categoryId, extraJson) {
  var page = Number(pageIndex) || 1;
  if (page > 1) {
    return JSON.stringify({ hasMore: false, list: [] });
  }
  return JSON.stringify({
    hasMore: false,
    list: [
      {
        videoId: 'legacy_bbb_01',
        title: '大雄兔 Big Buck Bunny（v1 兼容演示）',
        info: 'Blender Foundation · 开源测试电影',
        cover: 'https://peach.blender.org/wp-content/uploads/title_anouncement.jpg',
        duration: 596,
        durationStr: '09:56',
        badge: 'v1兼容',
        score: '9.4'
      },
      {
        videoId: 'legacy_sintel_02',
        title: '辛特尔 Sintel 预告片（v1 兼容演示）',
        info: 'Blender Foundation · 奇幻短片',
        cover: 'https://media.w3.org/2010/05/sintel/poster.png',
        duration: 52,
        durationStr: '00:52',
        badge: '高清MP4',
        score: '9.5'
      }
    ]
  });
}

/**
 * 旧版关键词搜索接口
 */
function getSearchList(keyword, pageIndex) {
  var kw = String(keyword || '').toLowerCase();
  var raw = JSON.parse(getCommonList(1, 'all', '{}'));
  var filtered = [];
  for (var i = 0; i < raw.list.length; i++) {
    var item = raw.list[i];
    if (!kw || item.title.toLowerCase().indexOf(kw) !== -1 || item.info.toLowerCase().indexOf(kw) !== -1) {
      filtered.push(item);
    }
  }
  return JSON.stringify({ hasMore: false, list: filtered });
}

/**
 * 旧版详情查询接口
 */
function getVideoDetail(videoId) {
  if (videoId === 'legacy_sintel_02') {
    return JSON.stringify({
      id: 'legacy_sintel_02',
      title: '辛特尔 Sintel（旧版协议迁移示例）',
      cover: 'https://media.w3.org/2010/05/sintel/poster.png',
      detail: 'Blender 开源奇幻短片演示条目。客户端通过兼容垫片自动将 detail/routes 映射为 YSP-v2 VideoDetail 模型。',
      infoShort: '正片预告 · CC-BY 3.0',
      routes: [
        {
          id: 'r1',
          title: 'W3C 官方流',
          episodes: [
            { vid: 'legacy_ep_sintel', title: '高清预告片' }
          ]
        }
      ]
    });
  }
  return JSON.stringify({
    id: 'legacy_bbb_01',
    title: '大雄兔 Big Buck Bunny（旧版协议迁移示例）',
    cover: 'https://peach.blender.org/wp-content/uploads/title_anouncement.jpg',
    detail: 'Blender 开源动画电影演示条目，示范旧版 getVideoDetail 到 YSP-v2 的无损映射。',
    infoShort: '正片 · CC-BY 3.0',
    routes: [
      {
        id: 'r1',
        title: 'Mux 自适应 HLS 线路',
        episodes: [
          { vid: 'legacy_ep_bbb_hls', title: 'HLS 自适应正片' }
        ]
      },
      {
        id: 'r2',
        title: 'W3C MP4 直连线路',
        episodes: [
          { vid: 'legacy_ep_bbb_mp4', title: 'MP4 片段直连' }
        ]
      }
    ]
  });
}

/**
 * 旧版播放地址解析接口：返回可直接在 media_kit 中播放的公开测试流
 */
function getVideoPlayUrl(episodeId) {
  if (episodeId === 'legacy_ep_sintel') {
    return JSON.stringify({
      url: 'https://media.w3.org/2010/05/sintel/trailer.mp4',
      format: 'mp4',
      quality: '720P'
    });
  }
  if (episodeId === 'legacy_ep_bbb_mp4') {
    return JSON.stringify({
      url: 'https://media.w3.org/2010/05/bunny/movie.mp4',
      format: 'mp4',
      quality: '720P'
    });
  }
  return JSON.stringify({
    url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
    format: 'hls',
    quality: '自适应高清'
  });
}
