import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/constants/oauth_client_ids.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/features/detail/widgets/cast_profile.dart';
import 'client.dart';

typedef Review = ({String author, String body, String source, String? url});

/// Supplemental catalog data only. Never forward a user's Simkl credentials.
class Metadata {
  final cast = <CastProfile>[];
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
          result.cast.add(
            CastProfile(
              name: person['name'] ?? '',
              role: p['character']?['name'] ?? 'Cast',
              image: person['image']?['medium'] ?? '',
              url: person['url'],
              source: 'TVmaze',
              load: person['id'] is int
                  ? () async {
                      final data = await result.read(
                        Uri.https('api.tvmaze.com', '/people/${person['id']}', {
                          'embed': 'castcredits',
                        }),
                      );
                      return CastBio(
                        image: data['image']?['original'],
                        facts: [
                          if (data['birthday'] != null)
                            "Born ${data['birthday']}",
                          if (data['country']?['name'] != null)
                            data['country']['name'],
                          if (data['deathday'] != null)
                            "Died ${data['deathday']}",
                        ],
                        works: {
                          for (final credit in rows(
                            data['_embedded']?['castcredits'],
                          ))
                            if (credit['_links']?['show']?['name']
                                case final String name)
                              name,
                        },
                      );
                    }
                  : null,
            ),
          );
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
            result.cast.add(
              CastProfile(
                name: name,
                role: t.title,
                image: '',
                source: 'IMDb search',
                url: Uri.https('www.imdb.com', '/find/', {
                  'q': name,
                  's': 'nm',
                }).toString(),
              ),
            );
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
          staff(perPage:20){edges{role node{id name{full} image{large} siteUrl}}}
          characters(sort:ROLE,perPage:25){edges{node{id name{full} image{large} siteUrl} voiceActors(language:JAPANESE){id name{full} image{large} siteUrl}}}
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
    final people = <int>{};
    for (final e in rows(m['characters']?['edges'])) {
      final character = e['node'];
      if (character is Json && character['id'] is int) {
        cast.add(_animeProfile(character, 'Character', character: true));
      }
      for (final a in rows(e['voiceActors'])) {
        if (a['id'] is! int) continue;
        people.add(a['id']);
        cast.add(
          _animeProfile(a, "Voice · ${character?['name']?['full'] ?? 'Cast'}"),
        );
      }
    }
    for (final edge in rows(m['staff']?['edges'])) {
      final artist = edge['node'];
      if (artist is Json && artist['id'] is int && people.add(artist['id'])) {
        cast.add(_animeProfile(artist, edge['role'] ?? 'Staff'));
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

  CastProfile _animeProfile(Json node, String role, {bool character = false}) {
    final kind = character ? 'Character' : 'Staff';
    final media = character ? 'media' : 'media: staffMedia';
    return CastProfile(
      name: node['name']?['full'] ?? 'Unknown',
      role: role,
      image: node['image']?['large'] ?? '',
      url: node['siteUrl'],
      source: 'AniList',
      load: () async {
        final response = await read(
          Uri.parse(AppConstants.anilistGraphqlUrl),
          body: jsonEncode({
            'query':
                '''
              query CastProfile(\$id: Int!) {
                $kind(id: \$id) {
                  name { native } age gender favourites description(asHtml: false)
                  $media(perPage: 12, sort: POPULARITY_DESC) {
                    nodes { title { romaji english } isAdult }
                  }
                }
              }
            ''',
            'variables': {'id': node['id']},
          }),
        );
        final Json data = response['data'][kind];
        return CastBio(
          description: data['description'],
          facts: [
            if (data['name']?['native'] != null) data['name']['native'],
            if (data['age'] != null) "Age ${data['age']}",
            if (data['gender'] != null) data['gender'],
            if (data['favourites'] != null) "${data['favourites']} favorites",
          ],
          works: {
            for (final work in rows(data['media']?['nodes']))
              if (SettingsManager().allowsMedia(work['isAdult']))
                if ((work['title']?['english'] ?? work['title']?['romaji'])
                    case final String title)
                  title,
          },
        );
      },
    );
  }

  Future<CastBio> _moviePerson(int id) async {
    final data = await read(
      Uri.https('api.themoviedb.org', '/3/person/$id', {
        'api_key': OAuthClientIds.tmdb,
        'append_to_response': 'combined_credits',
      }),
    );
    final credits =
        [
          ...rows(data['combined_credits']?['cast']),
          ...rows(data['combined_credits']?['crew']),
        ]..sort(
          (a, b) => ((b['popularity'] as num?) ?? 0).compareTo(
            (a['popularity'] as num?) ?? 0,
          ),
        );
    return CastBio(
      description: data['biography'],
      image: data['profile_path'] == null
          ? null
          : "https://image.tmdb.org/t/p/w342${data['profile_path']}",
      facts: [
        if (data['known_for_department'] != null) data['known_for_department'],
        if (data['birthday'] != null) "Born ${data['birthday']}",
        if (data['place_of_birth'] != null) data['place_of_birth'],
        if (data['deathday'] != null) "Died ${data['deathday']}",
      ],
      works: {
        for (final work in credits)
          if (SettingsManager().allowsMedia(work['adult']))
            if ((work['title'] ?? work['name']) case final String title) title,
      },
    );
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
      final credits = [
        ...rows(data['credits']?['cast']),
        for (final creator in rows(data['created_by']))
          {...creator, 'job': 'Creator'},
        for (final crew in rows(data['credits']?['crew']))
          if (const {
            'Director',
            'Screenplay',
            'Writer',
            'Original Music Composer',
          }.contains(crew['job']))
            crew,
      ];
      final seen = <(int, String)>{};
      for (final p in credits) {
        final personId = integer(p['id']);
        final role = (p['character'] ?? p['job'] ?? 'Cast').toString();
        if (personId != null && !seen.add((personId, role))) continue;
        cast.add(
          CastProfile(
            name: p['name'] ?? '',
            role: role,
            image: p['profile_path'] == null
                ? ''
                : 'https://image.tmdb.org/t/p/w342${p['profile_path']}',
            url: personId == null
                ? null
                : 'https://www.themoviedb.org/person/$personId',
            source: 'TMDB',
            load: personId == null ? null : () => _moviePerson(personId),
          ),
        );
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
