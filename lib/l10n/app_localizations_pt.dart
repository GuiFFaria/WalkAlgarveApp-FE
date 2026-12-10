// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Walk Algarve';

  @override
  String get loading => 'A carregar...';

  @override
  String get close => 'Fechar';

  @override
  String get language_switch_label => 'Mudar para inglês';

  @override
  String get back => 'Voltar';

  @override
  String get start => 'Iniciar';

  @override
  String get description => 'Descrição';

  @override
  String get zones => 'Zonas';

  @override
  String get trails => 'Trilhos';

  @override
  String get history => 'Histórico';

  @override
  String get profile => 'Perfil';

  @override
  String get settings => 'Definições';

  @override
  String get logout => 'Sair';

  @override
  String get favorites => 'Favoritos';

  @override
  String get explore => 'Explorar';

  @override
  String get coming_soon => 'Em breve';

  @override
  String get login => 'Entrar';

  @override
  String get register => 'Registar';

  @override
  String get account => 'Ainda não tem conta?';

  @override
  String get email_label => 'Email';

  @override
  String get password_label => 'Palavra-passe';

  @override
  String get confirm_password => 'Confirmar palavra-passe';

  @override
  String get username_label => 'Nome de utilizador';

  @override
  String get fill_all_fields => 'Por favor preencha todos os campos.';

  @override
  String get login_success => 'Login efetuado com sucesso!';

  @override
  String get login_failed => 'Falha no login.';

  @override
  String get passwords_no_match => 'As palavras-passe não coincidem.';

  @override
  String get register_requires_internet =>
      'Precisa de estar ligado à internet para se registar.';

  @override
  String get register_success =>
      'Registo efetuado com sucesso! Por favor faça login.';

  @override
  String get register_failed => 'Falha no registo.';

  @override
  String get no_connection_login =>
      'Sem conexão — precisa fazer login online primeiro.';

  @override
  String get session_expired =>
      'Sessão expirada — por favor faça login novamente.';

  @override
  String get aboutZone => 'Sobre esta zona';

  @override
  String get viewTrails => 'Ver trilhos';

  @override
  String get unlockZone => 'Desbloquear zona';

  @override
  String unlock_zone_title(String zone) {
    return 'Desbloquear $zone?';
  }

  @override
  String get unlock_zone_body =>
      'A zona é adicionada à sua conta. Por agora é gratuito.';

  @override
  String get unlock_zone_failed =>
      'Não foi possível desbloquear a zona. Verifique a ligação.';

  @override
  String get your_zones => 'As suas zonas';

  @override
  String get other_zones => 'Outras zonas';

  @override
  String get zone_unlocked => 'Desbloqueada';

  @override
  String get zone_locked => 'Bloqueada';

  @override
  String get zone_photo => 'Foto da zona';

  @override
  String get offline_zones =>
      'Sem ligação. A mostrar as zonas guardadas neste telemóvel.';

  @override
  String get welcome => 'Bem-vindo ao Algarve';

  @override
  String get no_zones_available => 'Nenhuma zona disponível.';

  @override
  String get select_municipality => 'Selecionar município';

  @override
  String get show_all => 'Mostrar todas';

  @override
  String get no_description => 'Sem descrição disponível.';

  @override
  String get no_trails_available => 'Nenhum trilho disponível.';

  @override
  String get untitled_trail => 'Trilho sem título';

  @override
  String get bike_friendly => 'Aceita bicicletas';

  @override
  String get no_bikes => 'Sem bicicletas';

  @override
  String get start_trail_title => 'Iniciar trilho?';

  @override
  String get start_trail_body => 'Deseja iniciar o percurso agora?';

  @override
  String get poi_default_name => 'Ponto de Interesse';

  @override
  String get fauna => 'Fauna';

  @override
  String get flora => 'Flora';

  @override
  String get geology => 'Geologia';

  @override
  String get about => 'Sobre';

  @override
  String get messages => 'Mensagens';

  @override
  String get send_message => 'Enviar mensagem';

  @override
  String get user_messages => 'Mensagens dos utilizadores';

  @override
  String get no_info => 'Sem informação disponível.';

  @override
  String get leave_message => 'Deixa uma mensagem';

  @override
  String get poi_messages_empty => 'Ainda não há mensagens.';

  @override
  String get poi_messages_error =>
      'Não foi possível carregar as mensagens. Tente novamente.';

  @override
  String get poi_messages_offline =>
      'Sem ligação. Não é possível carregar as mensagens.';

  @override
  String get poi_message_send_failed =>
      'Não foi possível enviar a mensagem. Tente novamente.';

  @override
  String get poi_message_send_offline =>
      'Sem ligação. A mensagem não foi enviada.';

  @override
  String get completed => 'Concluídos';

  @override
  String get change_language => 'Alterar idioma';

  @override
  String get language_portuguese => 'Português';

  @override
  String get language_english => 'English';

  @override
  String get change_password => 'Alterar palavra-passe';

  @override
  String get current_password_label => 'Palavra-passe atual';

  @override
  String get new_password_label => 'Nova palavra-passe';

  @override
  String get change_password_success => 'Palavra-passe atualizada.';

  @override
  String get change_password_failed =>
      'Não foi possível atualizar a palavra-passe. Tente novamente.';

  @override
  String get change_password_wrong_current =>
      'A palavra-passe atual está incorreta.';

  @override
  String get change_password_same_as_current =>
      'A nova palavra-passe tem de ser diferente da atual.';

  @override
  String get change_password_offline =>
      'Está sem ligação. Ligue-se à internet para alterar a palavra-passe.';

  @override
  String get rate_limited =>
      'Demasiadas tentativas. Tente novamente dentro de um minuto.';

  @override
  String get invalid_credentials => 'Email ou palavra-passe incorretos.';

  @override
  String get email_taken => 'Esse email já está registado.';

  @override
  String get username_taken => 'Esse nome de utilizador já está a ser usado.';

  @override
  String get weak_password =>
      'A palavra-passe é demasiado fraca. Escolha uma mais forte.';

  @override
  String get hidden_author => 'Caminhante';

  @override
  String get manage_offline_maps => 'Gerir mapas offline';

  @override
  String get trail_history_option => 'Histórico de trilhos';

  @override
  String get trail_photo => 'Foto do trilho';

  @override
  String get view_map => 'Ver mapa';

  @override
  String get offline_saved_data => 'Sem ligação. A mostrar dados guardados.';

  @override
  String get difficulty_easy => 'Fácil';

  @override
  String get difficulty_moderate => 'Moderado';

  @override
  String get difficulty_hard => 'Difícil';

  @override
  String get favorite_add => 'Adicionar aos favoritos';

  @override
  String get favorite_remove => 'Remover dos favoritos';

  @override
  String zone_subtitle(String zone) {
    return 'Zona de $zone';
  }

  @override
  String get favorite_added => 'Adicionado aos favoritos';

  @override
  String get favorite_removed => 'Removido dos favoritos';

  @override
  String get favorite_added_offline => 'Guardado como favorito (offline)';

  @override
  String get favorite_removed_offline => 'Removido dos favoritos (offline)';

  @override
  String get finish_trail_button => 'Terminar trilho';

  @override
  String get finish_trail_title => 'Terminar Trilho?';

  @override
  String get finish_trail_body =>
      'Ainda não chegou ao fim. O percurso fica guardado no histórico como não terminado.';

  @override
  String get finish_trail_rating => 'Avaliar este trilho';

  @override
  String get review_comment_hint => 'Deixe um comentário (opcional)...';

  @override
  String get finish => 'Terminar';

  @override
  String get trail_completed_title => 'Concluiu este trilho!';

  @override
  String get completion_distance => 'Distância';

  @override
  String get completion_duration => 'Duração';

  @override
  String get completion_points => 'Pontos visitados';

  @override
  String get completion_offline =>
      'Sem ligação. O percurso e a avaliação ficam guardados e são enviados quando voltar a ter rede.';

  @override
  String star_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count estrelas',
      one: '1 estrela',
    );
    return '$_temp0';
  }

  @override
  String get not_now => 'Agora não';

  @override
  String get total_distance => 'Total caminhado';

  @override
  String get total_time => 'Tempo total';

  @override
  String get walk_waiting =>
      'Percurso guardado neste telemóvel. Será enviado mais tarde.';

  @override
  String get walk_refused =>
      'Não foi possível guardar o percurso. Continua neste telemóvel, veja o Perfil.';

  @override
  String get walk_not_stored =>
      'Não foi possível guardar o percurso neste telemóvel.';

  @override
  String get walk_saved => 'Percurso guardado.';

  @override
  String get retry => 'Tentar de novo';

  @override
  String get unsaved_walk_title => 'Percurso não guardado';

  @override
  String get discard => 'Descartar';

  @override
  String get discard_walk_title => 'Descartar este percurso?';

  @override
  String get discard_walk_body =>
      'Será apagado deste telemóvel e não pode ser recuperado.';

  @override
  String get cancel => 'Cancelar';

  @override
  String get tracking_notification_title =>
      'O Walk Algarve está a registar o seu percurso';

  @override
  String get tracking_notification_text => 'Toque para voltar ao mapa';

  @override
  String get tracking_notification_channel => 'Registo do percurso';

  @override
  String get trail_history_incomplete => 'Incompleto';

  @override
  String get trail_history_empty =>
      'Ainda não fez nenhum percurso. Termine um trilho e aparecerá aqui.';

  @override
  String get trail_history_error =>
      'Não foi possível carregar o seu histórico. Tente novamente.';

  @override
  String get trail_history_offline_empty =>
      'Sem ligação e ainda não há histórico guardado neste telemóvel.';

  @override
  String get trail_history_refresh_failed =>
      'Não foi possível atualizar o histórico. A mostrar dados guardados.';

  @override
  String get favorites_empty =>
      'Ainda não há favoritos. Toque no coração de um trilho para o guardar aqui.';

  @override
  String get favorites_error =>
      'Não foi possível carregar os favoritos. Tente novamente.';

  @override
  String get favorites_offline_empty =>
      'Sem ligação e ainda não há favoritos guardados neste telemóvel.';

  @override
  String get favorites_refresh_failed =>
      'Não foi possível atualizar os favoritos. A mostrar dados guardados.';

  @override
  String get review_visibility_notice =>
      'A avaliação e o comentário ficam visíveis a outros utilizadores.';

  @override
  String get review_publish => 'Publicar avaliação';

  @override
  String get review_published_title => 'Avaliação publicada';

  @override
  String get review_published_body => 'Obrigado por partilhar a sua opinião.';

  @override
  String get review_waiting_title => 'Avaliação guardada';

  @override
  String get review_waiting_body =>
      'Será publicada mais tarde, quando puder ser enviada.';

  @override
  String get review_publish_failed =>
      'Não foi possível publicar a avaliação. Tente novamente.';

  @override
  String get review_already => 'Já avaliou este trilho.';

  @override
  String get review_view_reviews => 'Ver avaliações';

  @override
  String get review_view_history => 'Ver histórico';

  @override
  String get reviews => 'Avaliações';

  @override
  String get reviews_none => 'Ainda não há avaliações';

  @override
  String get reviews_empty_body =>
      'Conclua este trilho para deixar a primeira avaliação.';

  @override
  String get reviews_error =>
      'Não foi possível carregar as avaliações. Tente novamente.';

  @override
  String get reviews_offline =>
      'Sem ligação. Não é possível carregar as avaliações.';

  @override
  String get review_yours => 'A sua avaliação';

  @override
  String review_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avaliações',
      one: '1 avaliação',
    );
    return '$_temp0';
  }

  @override
  String reviews_average(String reviews) {
    return 'Média de 5 · $reviews';
  }

  @override
  String rating_out_of_five(int rating) {
    return '$rating de 5 estrelas';
  }

  @override
  String get profile_picture_upload_failed =>
      'Não foi possível enviar a foto. Tente novamente.';

  @override
  String get profile_picture_offline => 'Sem ligação. A foto não foi enviada.';

  @override
  String get profile_picture_unsupported =>
      'Este formato de imagem não é suportado. Escolha uma foto JPEG, PNG ou WebP.';

  @override
  String get trail_progress => 'Progresso';

  @override
  String get trail_time => 'Tempo';

  @override
  String trail_progress_total(String distance) {
    return 'de $distance';
  }

  @override
  String map_imagery_attribution(String sources) {
    return 'Imagem: $sources';
  }

  @override
  String get map_osm_attribution => '© Contribuidores do OpenStreetMap';

  @override
  String get compass_title => 'Bússola';

  @override
  String get compass_open => 'Abrir bússola';

  @override
  String get compass_reading => 'A ler a bússola';

  @override
  String get compass_unavailable =>
      'Não foi possível ler a bússola neste telemóvel.';

  @override
  String get compass_needs_location => 'A bússola precisa da sua localização.';

  @override
  String get compass_next_point => 'Próximo ponto';

  @override
  String get compass_straight_line => 'em linha reta';

  @override
  String get compass_your_coordinates => 'As suas coordenadas';

  @override
  String get compass_no_location => 'Localização ainda não disponível';

  @override
  String compass_dial_label(int degrees, String direction) {
    return 'Rumo $degrees graus, $direction.';
  }

  @override
  String compass_dial_point_label(String letter, int bearing) {
    return 'O ponto $letter está a $bearing graus.';
  }

  @override
  String compass_direction_name(String point) {
    String _temp0 = intl.Intl.selectLogic(point, {
      'n': 'Norte',
      'nne': 'Norte-nordeste',
      'ne': 'Nordeste',
      'ene': 'Este-nordeste',
      'e': 'Este',
      'ese': 'Este-sudeste',
      'se': 'Sudeste',
      'sse': 'Sul-sudeste',
      's': 'Sul',
      'ssw': 'Sul-sudoeste',
      'sw': 'Sudoeste',
      'wsw': 'Oeste-sudoeste',
      'w': 'Oeste',
      'wnw': 'Oeste-noroeste',
      'nw': 'Noroeste',
      'nnw': 'Norte-noroeste',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String compass_direction_short(String point) {
    String _temp0 = intl.Intl.selectLogic(point, {
      'n': 'N',
      'nne': 'NNE',
      'ne': 'NE',
      'ene': 'ENE',
      'e': 'E',
      'ese': 'ESE',
      'se': 'SE',
      'sse': 'SSE',
      's': 'S',
      'ssw': 'SSO',
      'sw': 'SO',
      'wsw': 'OSO',
      'w': 'O',
      'wnw': 'ONO',
      'nw': 'NO',
      'nnw': 'NNO',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get permissions => 'Permissões';

  @override
  String get permission_location => 'Localização';

  @override
  String get permission_notifications => 'Notificações';

  @override
  String get settings_cannot_open =>
      'Não foi possível abrir as definições. Altere isto nas definições do dispositivo ou do navegador.';

  @override
  String get app_version => 'Versão';

  @override
  String get map_data_credits => 'Dados do mapa';

  @override
  String get offline_map_download => 'Descarregar mapa';

  @override
  String get offline_map_hint =>
      'Mostra o mapa sem ligação, até cerca de 250 m do trilho.';

  @override
  String offline_map_downloading(int percent) {
    return 'A descarregar o mapa: $percent%';
  }

  @override
  String offline_map_ready(String size) {
    return 'Mapa disponível offline · $size';
  }

  @override
  String get offline_map_offline =>
      'Ligue-se à internet para descarregar o mapa.';

  @override
  String get offline_map_storage =>
      'Não foi possível guardar o mapa. Verifique o espaço livre no telemóvel.';

  @override
  String get offline_map_failed =>
      'Não foi possível descarregar o mapa. Tente mais tarde.';

  @override
  String get offline_maps_empty_title => 'Sem mapas offline';

  @override
  String get offline_maps_empty_body =>
      'Abra um trilho e descarregue o mapa para o ver sem ligação.';

  @override
  String get offline_map_delete => 'Apagar mapa';

  @override
  String get offline_map_delete_title => 'Apagar este mapa?';

  @override
  String offline_map_delete_body(String trail) {
    return '$trail voltará a precisar de ligação para mostrar o mapa.';
  }

  @override
  String get delete => 'Apagar';

  @override
  String get search_trails => 'Pesquisar trilhos';

  @override
  String get clear_search => 'Limpar pesquisa';

  @override
  String get filters => 'Filtros';

  @override
  String get filter_difficulty => 'Dificuldade';

  @override
  String filter_max_distance(String value) {
    return 'Distância máxima · $value';
  }

  @override
  String filter_max_duration(String value) {
    return 'Duração máxima · $value';
  }

  @override
  String get filter_no_limit => 'sem limite';

  @override
  String filter_up_to(String value) {
    return 'Até $value';
  }

  @override
  String get filter_route_type => 'Tipo de percurso';

  @override
  String get filter_all_routes => 'Todos';

  @override
  String get filter_circular => 'Circular';

  @override
  String get filter_linear => 'Linear';

  @override
  String get filter_bikes => 'Bicicletas';

  @override
  String get filter_bikes_only => 'Só trilhos que aceitam';

  @override
  String get sort_by => 'Ordenar por';

  @override
  String get sort_distance => 'Distância';

  @override
  String get sort_duration => 'Duração';

  @override
  String get sort_difficulty => 'Dificuldade';

  @override
  String get sort_rating => 'Avaliação';

  @override
  String get clear_filters => 'Limpar filtros';

  @override
  String show_trails(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ver $count trilhos',
      one: 'Ver 1 trilho',
    );
    return '$_temp0';
  }

  @override
  String trails_sorted_by(int count, String sort) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trilhos',
      one: '1 trilho',
    );
    return '$_temp0 · ordenado por $sort';
  }

  @override
  String get no_trails_found => 'Nenhum trilho encontrado';

  @override
  String get no_trails_found_body =>
      'Experimente outro nome ou retire alguns filtros.';

  @override
  String get clear_search_and_filters => 'Limpar pesquisa e filtros';

  @override
  String get condition_title => 'Estado do trilho';

  @override
  String get condition_good => 'Bom estado';

  @override
  String get condition_muddy => 'Lamacento';

  @override
  String get condition_overgrown => 'Vegetação densa';

  @override
  String get condition_obstacle => 'Obstáculo no caminho';

  @override
  String get condition_other => 'Outro';

  @override
  String get condition_still_there => 'Ainda está';

  @override
  String get condition_resolved => 'Resolvido';

  @override
  String condition_age(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Há $days dias',
      one: 'Ontem',
      zero: 'Hoje',
    );
    return '$_temp0';
  }

  @override
  String condition_confirmations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count caminhantes confirmam',
      one: '1 caminhante confirma',
    );
    return '$_temp0';
  }

  @override
  String condition_see_all(int count) {
    return 'Ver todos os relatos ($count)';
  }

  @override
  String get condition_report => 'Reportar estado';

  @override
  String get condition_reports => 'Relatos';

  @override
  String get condition_last_days => 'Últimos 30 dias';

  @override
  String get condition_none => 'Sem relatos recentes';

  @override
  String get condition_none_body =>
      'Se percorreu este trilho há pouco, conte como o encontrou.';

  @override
  String get condition_yours => 'O seu relato';

  @override
  String get condition_flag => 'Denunciar relato';

  @override
  String get condition_flagged => 'Denunciado';

  @override
  String get condition_flag_confirm => 'Denuncie relatos falsos ou ofensivos.';

  @override
  String get condition_flag_action => 'Denunciar';

  @override
  String get condition_question => 'Como está o trilho?';

  @override
  String get condition_note => 'Nota (opcional)';

  @override
  String get condition_note_hint => 'O que encontrou e onde?';

  @override
  String get condition_visibility =>
      'O seu relato fica visível para outros utilizadores durante 30 dias.';

  @override
  String get condition_publish => 'Publicar relato';

  @override
  String get condition_published => 'Relato publicado.';

  @override
  String get condition_answer_sent => 'Obrigado pela resposta.';

  @override
  String get condition_offline =>
      'Sem ligação. É preciso ligação para reportar ou responder.';

  @override
  String get condition_needs_connection => 'É preciso ligação à internet.';

  @override
  String get condition_load_failed => 'Não foi possível carregar os relatos.';

  @override
  String get condition_no_recent_walk =>
      'Só quem percorreu este trilho nos últimos 7 dias o pode reportar. Se está a percorrê-lo, termine primeiro a caminhada.';

  @override
  String get condition_report_flagged =>
      'O seu relato deste trilho foi denunciado. Ainda não pode publicar outro.';

  @override
  String get condition_own_report =>
      'Não pode responder ao seu próprio relato.';

  @override
  String get condition_already_voted => 'Já respondeu a este relato.';

  @override
  String get condition_already_flagged => 'Já denunciou este relato.';

  @override
  String get condition_gone => 'Este relato já não está ativo.';

  @override
  String get condition_send_failed => 'Não foi possível enviar. Tente de novo.';

  @override
  String get achievements_title => 'Passaporte e pontos';

  @override
  String points_today(int earned, int cap) {
    return 'Hoje: $earned de $cap pontos';
  }

  @override
  String points_amount(int points) {
    return '+$points pts';
  }

  @override
  String get points_history_empty => 'Ainda sem pontos';

  @override
  String get points_history_empty_body =>
      'Visite pontos de interesse e conclua trilhos para ganhar os primeiros pontos.';

  @override
  String get points_history_error =>
      'Não foi possível carregar o histórico de pontos.';

  @override
  String get points_history_offline_empty =>
      'Sem ligação e sem histórico de pontos guardado.';

  @override
  String get points_load_more => 'Carregar mais';

  @override
  String get points_load_more_failed =>
      'Não foi possível carregar mais entradas. Tente de novo.';

  @override
  String get points_kind_poi_first_visit =>
      'Primeira visita a um ponto de interesse';

  @override
  String get points_kind_trail_completion => 'Trilho concluído';

  @override
  String get points_kind_report_confirmed => 'Reporte de trilho confirmado';

  @override
  String get points_kind_other => 'Pontos ganhos';

  @override
  String get badges_title => 'Medalhas';

  @override
  String get badge_track_distance => 'Distância';

  @override
  String get badge_track_trails => 'Trilhos';

  @override
  String get badge_track_reports => 'Repórter';

  @override
  String get badge_tier_bronze => 'Bronze';

  @override
  String get badge_tier_silver => 'Prata';

  @override
  String get badge_tier_gold => 'Ouro';

  @override
  String badge_progress_distance(String progress, int goal) {
    return '$progress / $goal km';
  }

  @override
  String badge_progress_count(int progress, int goal) {
    return '$progress / $goal';
  }

  @override
  String get badge_all_unlocked => 'Todos os níveis desbloqueados';

  @override
  String get badge_celebration_title => 'Medalha desbloqueada';

  @override
  String get passport_title => 'Passaporte';

  @override
  String get passport_empty => 'Ainda sem selos';

  @override
  String get passport_empty_body =>
      'Conclua um trilho para ganhar o primeiro selo.';

  @override
  String passport_stamp_on(String date) {
    return 'Concluído em $date';
  }

  @override
  String get achievements_how_title => 'Como ganhar pontos';

  @override
  String achievements_how_body(int cap) {
    return 'Visite pontos de interesse num trilho, conclua trilhos e tenha os seus reportes de trilho confirmados por outros caminhantes. Pode ganhar até $cap pontos por dia.';
  }

  @override
  String get achievements_rewards_note =>
      'Recompensas de parceiros em preparação.';

  @override
  String get achievements_error =>
      'Não foi possível carregar o passaporte e os pontos.';

  @override
  String get achievements_offline_empty => 'Sem ligação e sem dados guardados.';

  @override
  String get achievements_refresh_failed =>
      'Não foi possível atualizar. A mostrar dados guardados.';

  @override
  String get achievements_screen_title => 'Conquistas';

  @override
  String get points_screen_title => 'Os seus pontos';

  @override
  String points_total(int points) {
    return '$points pontos';
  }

  @override
  String get points_see_history => 'Ver histórico ›';

  @override
  String get points_footer_note =>
      'Os pontos são atribuídos depois de a caminhada ser enviada.';

  @override
  String badge_to_tier(String tier) {
    return 'para $tier';
  }

  @override
  String get badge_unit_trails => 'trilhos';

  @override
  String get badge_unit_reports => 'relatos confirmados';

  @override
  String get badge_celebration_view => 'Ver conquistas';

  @override
  String badge_celebration_line(String track, String tier, String text) {
    return '$track · $tier: $text';
  }

  @override
  String badge_achievement_distance(int goal) {
    return 'caminhou $goal km.';
  }

  @override
  String badge_achievement_trails(int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal trilhos',
      one: '1 trilho',
    );
    return 'concluiu $_temp0.';
  }

  @override
  String badge_achievement_reports(int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal relatos confirmados',
      one: '1 relato confirmado',
    );
    return 'teve $_temp0.';
  }

  @override
  String get notifications_section => 'Alertas';

  @override
  String get notification_badges_title => 'Alertas de medalhas';

  @override
  String get notification_badges_subtitle =>
      'Avisar-me quando desbloqueio uma medalha com a app fechada';

  @override
  String get notification_weekly_title => 'Resumo semanal';

  @override
  String get notification_weekly_subtitle =>
      'À segunda-feira às 09:00, com a distância da semana anterior';

  @override
  String get notification_blocked =>
      'As notificações estão desativadas para esta app.';

  @override
  String get notification_open_settings => 'Abrir definições';

  @override
  String get weekly_summary_notification_title => 'A sua semana nos trilhos';

  @override
  String weekly_summary_notification_body(String distance) {
    return 'Caminhou $distance na semana passada. Veja as suas caminhadas.';
  }
}
