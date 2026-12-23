import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/constants/oauth_client_ids.dart';
import 'client.dart';

typedef Person = ({String name, String role, String image, String? url});
typedef Review = ({String author, String body, String source, String? url});

/// Supplemental catalog data only. Never forward a user's Simkl credentials.
class Metadata {
  final cast = <Person>[];
  final reviews = <Review>[];
  final production = <String, Set<String>>{};
  final keywords = <String>{};
  final links = <String, String>{};
  final streams = <String, String>{};
  final providers = <String, Json>{};
  bool failed = false;
  final sources = <String>{};

  void add(String label, dynamic value) {
    if (value is List) {
      for (final v in value) {
        add(label, v);
      }
    } else if (value is String && value.trim().isNotEmpty) {
      (production[label] ??= {}).add(value.trim());
    }
  }

  Future<Json> read(Uri url, {String? body}) async {
    final response =
        await (body == null
                ? http.get(url)
                : http.post(
                    url,
                    headers: {'Content-Type': 'application/json'},
                    body: body,
                  ))
            .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw StateError('Catalog unavailable');
    return jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  }

  static Future<Metadata> load(TitleData t) async {
    final result = Metadata();
    final ids = t.raw['ids'] as Json? ?? {};
    final imdb = ids['imdb']?.toString();
    final tmdb = integer(ids['tmdb']);
    final movie = t.kind == Kind.movies || t.raw['anime_type'] == 'movie';
    final type = movie ? 'movie' : 'tv';
    final anime = integer(ids['anilist']);
    final mal = integer(ids['mal']);
    if (imdb != null && RegExp(r'^tt\d+$').hasMatch(imdb)) {
      result.links['IMDb'] = 'https://www.imdb.com/title/$imdb/';
    }
    if (tmdb != null) {
      result.links['TMDB'] = 'https://www.themoviedb.org/$type/$tmdb';
    }
    if (anime != null) {
      result.links['AniList'] = 'https://anilist.co/anime/$anime';
    }
    if (mal != null) {
      result.links['MyAnimeList'] = 'https://myanimelist.net/anime/$mal';
    }
    if (t.kind != Kind.movies && integer(ids['tvdb']) != null) {
      result.links['TheTVDB'] =
          'https://thetvdb.com/?tab=series&id=${ids['tvdb']}';
    }
    result.add('Directed by', t.raw['director']);
    result.add(
      'Production',
      rows(t.raw['studios']).map((s) => s['name']).toList(),
    );
    if (t.kind == Kind.anime && (anime != null || mal != null)) {
      try {
        await result.anilist(anime, mal);
      } catch (_) {
        result.failed = true;
      }
    }
    if (tmdb != null && OAuthClientIds.tmdb.isNotEmpty) {
      try {
        await result.movieDb(type, tmdb);
      } catch (_) {
        result.failed = true;
      }
    }
    if (t.kind == Kind.tv &&
        result.cast.isEmpty &&
        (imdb != null || integer(ids['tvdb']) != null)) {
      try {
        final lookup = await result.read(
          Uri.https(
            'api.tvmaze.com',
            '/lookup/shows',
            imdb != null ? {'imdb': imdb} : {'thetvdb': ids['tvdb'].toString()},
          ),
        );
        final show = await result.read(
          Uri.https('api.tvmaze.com', '/shows/${lookup['id']}', {
            'embed[]': ['cast', 'crew'],
          }),
        );
        result.sources.add('TVmaze');
        if (show['url'] != null) result.links['TVmaze'] = show['url'];
        result.add('Languages', show['language']);
        result.add('Countries', show['network']?['country']?['name']);
        if (show['officialSite'] != null)
          result.links['Official website'] = show['officialSite'];
        final channel = show['webChannel'];
        if (channel?['name'] != null && channel?['officialSite'] != null)
          result.streams[channel['name']] = channel['officialSite'];
        for (final p in rows(show['_embedded']?['cast'])) {
          final person = p['person'];
          result.cast.add((
            name: person['name'] ?? '',
            role: p['character']?['name'] ?? 'Cast',
            image: person['image']?['medium'] ?? '',
            url: person['url'],
          ));
        }
        for (final credit in rows(show['_embedded']?['crew'])) {
          final name = credit['person']?['name'];
          if (credit['type'] == 'Creator') result.add('Created by', name);
          if (credit['type'] == 'Director') result.add('Directed by', name);
          if (credit['type'] == 'Executive Producer')
            result.add('Executive producers', name);
        }
      } catch (_) {
        /* Fall through to the IMDb ID lookup. */
      }
    }
    if (result.cast.isEmpty && result.links.containsKey('IMDb')) {
      try {
        final data = await result.read(
          Uri.https(
            'v3-cinemeta.strem.io',
            '/meta/${movie ? 'movie' : 'series'}/$imdb.json',
          ),
        );
        final meta = data['meta'];
        if (meta?['imdb_id'] == imdb || meta?['id'] == imdb) {
          result.sources.add('Cinemeta');
          result.add('Directed by', meta['director']);
          result.add('Written by', meta['writer']);
          result.add('Countries', meta['country']);
          result.add('Languages', meta['language']);
          for (final name
              in (meta['cast'] as List? ?? []).whereType<String>()) {
            result.cast.add((name: name, role: 'Cast', image: '', url: null));
          }
        }
      } catch (_) {
        result.failed = true;
      }
    }
    if (!result.production.containsKey('Languages')) {
      result.add('Languages', t.raw['original_language'] ?? t.raw['language']);
    }
    if (!result.production.containsKey('Countries')) {
      result.add('Countries', t.raw['country']);
    }
    return result;
  }

  Future<void> anilist(int? id, int? mal) async {
    final json = await read(
      Uri.parse(AppConstants.anilistGraphqlUrl),
      body: jsonEncode({
        'query': r'''query($id:Int,$mal:Int){
        Media(id:$id,idMal:$mal,type:ANIME){
          tags{name isMediaSpoiler isGeneralSpoiler}
          studios{nodes{name}}
          staff(perPage:20){edges{role node{name{full}}}}
          characters(sort:ROLE,perPage:25){edges{node{name{full}} voiceActors(language:JAPANESE){name{full} image{large} siteUrl}}}
          externalLinks{site type url}
          reviews(perPage:12,sort:RATING_DESC){nodes{user{name} body siteUrl}}
        }
      }''',
        'variables': id != null ? {'id': id} : {'mal': mal},
      }),
    );
    final Json m = json['data']['Media'];
    sources.add('AniList');
    for (final tag in rows(m['tags'])) {
      if (tag['isMediaSpoiler'] != true && tag['isGeneralSpoiler'] != true) {
        keywords.add(tag['name']);
      }
    }
    for (final s in rows(m['studios']?['nodes'])) {
      add('Production', s['name']);
    }
    for (final s in rows(m['staff']?['edges'])) {
      if (s['role'] == 'Director') {
        add('Directed by', s['node']?['name']?['full']);
      }
      if (s['role'] == 'Original Creator') {
        add('Created by', s['node']?['name']?['full']);
      }
    }
    for (final e in rows(m['characters']?['edges'])) {
      for (final a in rows(e['voiceActors'])) {
        cast.add((
          name: '${a['name']['full']}',
          role: e['node']?['name']?['full'] ?? 'Voice',
          image: a['image']?['large'] ?? '',
          url: a['siteUrl'],
        ));
      }
    }
    for (final l in rows(m['externalLinks'])) {
      if (l['url'] != null) {
        (l['type'] == 'STREAMING' ? streams : links)[l['site']] = l['url'];
      }
    }
    for (final r in rows(m['reviews']?['nodes'])) {
      reviews.add((
        author: r['user']?['name'] ?? 'AniList user',
        body: r['body'] ?? '',
        source: 'AniList',
        url: r['siteUrl'],
      ));
    }
  }

  Future<void> movieDb(String type, int id) async {
    final data = await read(
      Uri.https('api.themoviedb.org', '/3/$type/$id', {
        'api_key': OAuthClientIds.tmdb,
        'append_to_response': 'credits,keywords,reviews,watch/providers',
      }),
    );
    sources.add('TMDB');
    for (final p in rows(data['created_by'])) {
      add('Created by', p['name']);
    }
    for (final p in rows(data['credits']?['crew'])) {
      if (p['job'] == 'Director') add('Directed by', p['name']);
    }
    for (final p in rows(data['production_companies'])) {
      add('Production', p['name']);
    }
    for (final p in rows(data['production_countries'])) {
      add('Countries', p['name']);
    }
    for (final p in rows(data['spoken_languages'])) {
      add('Languages', p['english_name'] ?? p['name']);
    }
    for (final k in rows(
      data['keywords']?['keywords'] ?? data['keywords']?['results'],
    )) {
      keywords.add(k['name']);
    }
    if (cast.isEmpty) {
      for (final p in rows(data['credits']?['cast'])) {
        cast.add((
          name: p['name'] ?? '',
          role: p['character'] ?? '',
          image: p['profile_path'] == null
              ? ''
              : 'https://image.tmdb.org/t/p/w342${p['profile_path']}',
          url: 'https://www.themoviedb.org/person/${p['id']}',
        ));
      }
    }
    for (final r in rows(data['reviews']?['results'])) {
      reviews.add((
        author: r['author'] ?? 'TMDB user',
        body: r['content'] ?? '',
        source: 'TMDB',
        url: r['url'],
      ));
    }
    final regions = data['watch/providers']?['results'];
    if (regions is Json) providers.addAll(regions.cast<String, Json>());
    if ((data['homepage'] ?? '').isNotEmpty) {
      links['Official website'] = data['homepage'];
    }
  }
}
