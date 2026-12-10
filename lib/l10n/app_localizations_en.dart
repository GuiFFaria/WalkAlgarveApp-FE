// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Walk Algarve';

  @override
  String get loading => 'Loading...';

  @override
  String get close => 'Close';

  @override
  String get language_switch_label => 'Switch to Portuguese';

  @override
  String get back => 'Back';

  @override
  String get start => 'Start';

  @override
  String get description => 'Description';

  @override
  String get zones => 'Zones';

  @override
  String get trails => 'Trails';

  @override
  String get history => 'History';

  @override
  String get profile => 'Profile';

  @override
  String get settings => 'Settings';

  @override
  String get logout => 'Logout';

  @override
  String get favorites => 'Favorites';

  @override
  String get explore => 'Explore';

  @override
  String get coming_soon => 'Coming soon';

  @override
  String get login => 'Login';

  @override
  String get register => 'Register';

  @override
  String get account => 'Don\'t have an account?';

  @override
  String get email_label => 'Email';

  @override
  String get password_label => 'Password';

  @override
  String get confirm_password => 'Confirm Password';

  @override
  String get username_label => 'Username';

  @override
  String get fill_all_fields => 'Please fill in all fields.';

  @override
  String get login_success => 'Login successful!';

  @override
  String get login_failed => 'Login failed.';

  @override
  String get passwords_no_match => 'Passwords do not match.';

  @override
  String get register_requires_internet =>
      'You must be connected to the internet to register.';

  @override
  String get register_success => 'Registration successful! Please login.';

  @override
  String get register_failed => 'Registration failed.';

  @override
  String get no_connection_login =>
      'No connection — please log in online first.';

  @override
  String get session_expired => 'Session expired — please log in again.';

  @override
  String get aboutZone => 'About this zone';

  @override
  String get viewTrails => 'View Trails';

  @override
  String get unlockZone => 'Unlock zone';

  @override
  String unlock_zone_title(String zone) {
    return 'Unlock $zone?';
  }

  @override
  String get unlock_zone_body =>
      'The zone is added to your account. It\'s free for now.';

  @override
  String get unlock_zone_failed =>
      'Couldn\'t unlock the zone. Check your connection.';

  @override
  String get your_zones => 'Your zones';

  @override
  String get other_zones => 'Other zones';

  @override
  String get zone_unlocked => 'Unlocked';

  @override
  String get zone_locked => 'Locked';

  @override
  String get zone_photo => 'Zone photo';

  @override
  String get offline_zones =>
      'No connection. Showing zones saved on this phone.';

  @override
  String get welcome => 'Welcome to Algarve';

  @override
  String get no_zones_available => 'No zones available.';

  @override
  String get select_municipality => 'Select Municipality';

  @override
  String get show_all => 'Show All';

  @override
  String get no_description => 'No description available.';

  @override
  String get no_trails_available => 'No trails available.';

  @override
  String get untitled_trail => 'Untitled Trail';

  @override
  String get bike_friendly => 'Bike Friendly';

  @override
  String get no_bikes => 'No Bikes';

  @override
  String get start_trail_title => 'Start trail?';

  @override
  String get start_trail_body => 'Do you want to start the trail now?';

  @override
  String get poi_default_name => 'Point of Interest';

  @override
  String get fauna => 'Fauna';

  @override
  String get flora => 'Flora';

  @override
  String get geology => 'Geology';

  @override
  String get about => 'About';

  @override
  String get messages => 'Messages';

  @override
  String get send_message => 'Send message';

  @override
  String get user_messages => 'User messages';

  @override
  String get no_info => 'No information available.';

  @override
  String get leave_message => 'Leave a message';

  @override
  String get poi_messages_empty => 'No messages yet.';

  @override
  String get poi_messages_error =>
      'Couldn\'t load the messages. Please try again.';

  @override
  String get poi_messages_offline =>
      'No connection. Messages can\'t be loaded.';

  @override
  String get poi_message_send_failed =>
      'Couldn\'t send your message. Please try again.';

  @override
  String get poi_message_send_offline =>
      'No connection. Your message wasn\'t sent.';

  @override
  String get completed => 'Completed';

  @override
  String get change_language => 'Change language';

  @override
  String get language_portuguese => 'Português';

  @override
  String get language_english => 'English';

  @override
  String get change_password => 'Change password';

  @override
  String get current_password_label => 'Current password';

  @override
  String get new_password_label => 'New password';

  @override
  String get change_password_success => 'Password updated.';

  @override
  String get change_password_failed =>
      'Could not update your password. Please try again.';

  @override
  String get change_password_wrong_current =>
      'Your current password is incorrect.';

  @override
  String get change_password_same_as_current =>
      'The new password must be different from the current one.';

  @override
  String get change_password_offline =>
      'You are offline. Connect to the internet to change your password.';

  @override
  String get rate_limited => 'Too many attempts. Please try again in a minute.';

  @override
  String get invalid_credentials => 'Incorrect email or password.';

  @override
  String get email_taken => 'That email is already registered.';

  @override
  String get username_taken => 'That username is already taken.';

  @override
  String get weak_password =>
      'That password is too weak. Choose a stronger one.';

  @override
  String get hidden_author => 'Hiker';

  @override
  String get manage_offline_maps => 'Manage offline maps';

  @override
  String get trail_history_option => 'Trail history';

  @override
  String get trail_photo => 'Trail photo';

  @override
  String get view_map => 'View map';

  @override
  String get offline_saved_data => 'No connection. Showing saved data.';

  @override
  String get difficulty_easy => 'Easy';

  @override
  String get difficulty_moderate => 'Moderate';

  @override
  String get difficulty_hard => 'Hard';

  @override
  String get favorite_add => 'Add to favorites';

  @override
  String get favorite_remove => 'Remove from favorites';

  @override
  String zone_subtitle(String zone) {
    return '$zone zone';
  }

  @override
  String get favorite_added => 'Added to favorites';

  @override
  String get favorite_removed => 'Removed from favorites';

  @override
  String get favorite_added_offline => 'Saved as favorite (offline)';

  @override
  String get favorite_removed_offline => 'Removed from favorites (offline)';

  @override
  String get finish_trail_button => 'Finish trail';

  @override
  String get finish_trail_title => 'Finish Trail?';

  @override
  String get finish_trail_body =>
      'You haven\'t reached the end yet. The walk is saved to your history as not completed.';

  @override
  String get finish_trail_rating => 'Rate this trail';

  @override
  String get review_comment_hint => 'Leave a comment (optional)...';

  @override
  String get finish => 'Finish';

  @override
  String get trail_completed_title => 'You completed this trail!';

  @override
  String get completion_distance => 'Distance';

  @override
  String get completion_duration => 'Duration';

  @override
  String get completion_points => 'Points visited';

  @override
  String get completion_offline =>
      'No connection. The walk and your rating are kept and sent when you are back online.';

  @override
  String star_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stars',
      one: '1 star',
    );
    return '$_temp0';
  }

  @override
  String get not_now => 'Not now';

  @override
  String get total_distance => 'Distance walked';

  @override
  String get total_time => 'Total time';

  @override
  String get walk_waiting => 'Walk kept on this phone. It will be sent later.';

  @override
  String get walk_refused =>
      'The walk couldn\'t be saved. It is kept on this phone, see Profile.';

  @override
  String get walk_not_stored => 'The walk couldn\'t be saved on this phone.';

  @override
  String get walk_saved => 'Walk saved.';

  @override
  String get retry => 'Retry';

  @override
  String get unsaved_walk_title => 'Walk not saved';

  @override
  String get discard => 'Discard';

  @override
  String get discard_walk_title => 'Discard this walk?';

  @override
  String get discard_walk_body =>
      'It will be deleted from this phone and cannot be recovered.';

  @override
  String get cancel => 'Cancel';

  @override
  String get tracking_notification_title =>
      'Walk Algarve is tracking your walk';

  @override
  String get tracking_notification_text => 'Tap to return to the map';

  @override
  String get tracking_notification_channel => 'Walk tracking';

  @override
  String get trail_history_incomplete => 'Incomplete';

  @override
  String get trail_history_empty =>
      'No walks yet. Finish a trail and it will show up here.';

  @override
  String get trail_history_error =>
      'Couldn\'t load your history. Please try again.';

  @override
  String get trail_history_offline_empty =>
      'No connection, and no history is saved on this phone yet.';

  @override
  String get trail_history_refresh_failed =>
      'Couldn\'t refresh your history. Showing saved data.';

  @override
  String get favorites_empty =>
      'No favorites yet. Tap the heart on a trail to keep it here.';

  @override
  String get favorites_error =>
      'Couldn\'t load your favorites. Please try again.';

  @override
  String get favorites_offline_empty =>
      'No connection, and no favorites are saved on this phone yet.';

  @override
  String get favorites_refresh_failed =>
      'Couldn\'t refresh your favorites. Showing saved data.';

  @override
  String get review_visibility_notice =>
      'Your rating and comment are visible to other users.';

  @override
  String get review_publish => 'Publish review';

  @override
  String get review_published_title => 'Review published';

  @override
  String get review_published_body => 'Thank you for sharing your opinion.';

  @override
  String get review_waiting_title => 'Review saved';

  @override
  String get review_waiting_body =>
      'It will be published later, once it can be sent.';

  @override
  String get review_publish_failed =>
      'Couldn\'t publish your review. Please try again.';

  @override
  String get review_already => 'You have already reviewed this trail.';

  @override
  String get review_view_reviews => 'View reviews';

  @override
  String get review_view_history => 'View history';

  @override
  String get reviews => 'Reviews';

  @override
  String get reviews_none => 'No reviews yet';

  @override
  String get reviews_empty_body =>
      'Complete this trail to leave the first one.';

  @override
  String get reviews_error => 'Couldn\'t load the reviews. Please try again.';

  @override
  String get reviews_offline => 'No connection. Reviews can\'t be loaded.';

  @override
  String get review_yours => 'Your review';

  @override
  String review_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '1 review',
    );
    return '$_temp0';
  }

  @override
  String reviews_average(String reviews) {
    return 'Average out of 5 · $reviews';
  }

  @override
  String rating_out_of_five(int rating) {
    return '$rating out of 5 stars';
  }

  @override
  String get profile_picture_upload_failed =>
      'Couldn\'t upload the photo. Please try again.';

  @override
  String get profile_picture_offline =>
      'No connection. The photo wasn\'t uploaded.';

  @override
  String get profile_picture_unsupported =>
      'This image format isn\'t supported. Choose a JPEG, PNG or WebP photo.';

  @override
  String get trail_progress => 'Progress';

  @override
  String get trail_time => 'Time';

  @override
  String trail_progress_total(String distance) {
    return 'of $distance';
  }

  @override
  String map_imagery_attribution(String sources) {
    return 'Imagery: $sources';
  }

  @override
  String get map_osm_attribution => '© OpenStreetMap contributors';

  @override
  String get compass_title => 'Compass';

  @override
  String get compass_open => 'Open compass';

  @override
  String get compass_reading => 'Reading the compass';

  @override
  String get compass_unavailable => 'Couldn\'t read the compass on this phone.';

  @override
  String get compass_needs_location => 'The compass needs your location.';

  @override
  String get compass_next_point => 'Next point';

  @override
  String get compass_straight_line => 'straight line';

  @override
  String get compass_your_coordinates => 'Your coordinates';

  @override
  String get compass_no_location => 'Location not available yet';

  @override
  String compass_dial_label(int degrees, String direction) {
    return 'Heading $degrees degrees, $direction.';
  }

  @override
  String compass_dial_point_label(String letter, int bearing) {
    return 'Point $letter is at $bearing degrees.';
  }

  @override
  String compass_direction_name(String point) {
    String _temp0 = intl.Intl.selectLogic(point, {
      'n': 'North',
      'nne': 'North-northeast',
      'ne': 'Northeast',
      'ene': 'East-northeast',
      'e': 'East',
      'ese': 'East-southeast',
      'se': 'Southeast',
      'sse': 'South-southeast',
      's': 'South',
      'ssw': 'South-southwest',
      'sw': 'Southwest',
      'wsw': 'West-southwest',
      'w': 'West',
      'wnw': 'West-northwest',
      'nw': 'Northwest',
      'nnw': 'North-northwest',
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
      'ssw': 'SSW',
      'sw': 'SW',
      'wsw': 'WSW',
      'w': 'W',
      'wnw': 'WNW',
      'nw': 'NW',
      'nnw': 'NNW',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get permissions => 'Permissions';

  @override
  String get permission_location => 'Location';

  @override
  String get permission_notifications => 'Notifications';

  @override
  String get settings_cannot_open =>
      'Couldn\'t open the settings. Change this in your device or browser settings.';

  @override
  String get app_version => 'Version';

  @override
  String get map_data_credits => 'Map data';

  @override
  String get offline_map_download => 'Download map';

  @override
  String get offline_map_hint =>
      'Shows the map without a connection, up to about 250 m from the trail.';

  @override
  String offline_map_downloading(int percent) {
    return 'Downloading map: $percent%';
  }

  @override
  String offline_map_ready(String size) {
    return 'Map available offline · $size';
  }

  @override
  String get offline_map_offline =>
      'Connect to the internet to download the map.';

  @override
  String get offline_map_storage =>
      'Couldn\'t save the map. Check the free space on your phone.';

  @override
  String get offline_map_failed =>
      'Couldn\'t download the map. Try again later.';

  @override
  String get offline_maps_empty_title => 'No offline maps';

  @override
  String get offline_maps_empty_body =>
      'Open a trail and download its map to see it without a connection.';

  @override
  String get offline_map_delete => 'Delete map';

  @override
  String get offline_map_delete_title => 'Delete this map?';

  @override
  String offline_map_delete_body(String trail) {
    return '$trail will need a connection to show the map again.';
  }

  @override
  String get delete => 'Delete';

  @override
  String get search_trails => 'Search trails';

  @override
  String get clear_search => 'Clear search';

  @override
  String get filters => 'Filters';

  @override
  String get filter_difficulty => 'Difficulty';

  @override
  String filter_max_distance(String value) {
    return 'Maximum distance · $value';
  }

  @override
  String filter_max_duration(String value) {
    return 'Maximum duration · $value';
  }

  @override
  String get filter_no_limit => 'no limit';

  @override
  String filter_up_to(String value) {
    return 'Up to $value';
  }

  @override
  String get filter_route_type => 'Route type';

  @override
  String get filter_all_routes => 'All';

  @override
  String get filter_circular => 'Circular';

  @override
  String get filter_linear => 'Linear';

  @override
  String get filter_bikes => 'Bikes';

  @override
  String get filter_bikes_only => 'Only trails that allow them';

  @override
  String get sort_by => 'Sort by';

  @override
  String get sort_distance => 'Distance';

  @override
  String get sort_duration => 'Duration';

  @override
  String get sort_difficulty => 'Difficulty';

  @override
  String get sort_rating => 'Rating';

  @override
  String get clear_filters => 'Clear filters';

  @override
  String show_trails(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count trails',
      one: 'Show 1 trail',
    );
    return '$_temp0';
  }

  @override
  String trails_sorted_by(int count, String sort) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trails',
      one: '1 trail',
    );
    return '$_temp0 · sorted by $sort';
  }

  @override
  String get no_trails_found => 'No trails found';

  @override
  String get no_trails_found_body => 'Try another name or remove some filters.';

  @override
  String get clear_search_and_filters => 'Clear search and filters';

  @override
  String get condition_title => 'Trail condition';

  @override
  String get condition_good => 'Good condition';

  @override
  String get condition_muddy => 'Muddy';

  @override
  String get condition_overgrown => 'Overgrown';

  @override
  String get condition_obstacle => 'Obstacle on the path';

  @override
  String get condition_other => 'Other';

  @override
  String get condition_still_there => 'Still there';

  @override
  String get condition_resolved => 'Resolved';

  @override
  String condition_age(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: 'Yesterday',
      zero: 'Today',
    );
    return '$_temp0';
  }

  @override
  String condition_confirmations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count walkers confirm',
      one: '1 walker confirms',
    );
    return '$_temp0';
  }

  @override
  String condition_see_all(int count) {
    return 'See all reports ($count)';
  }

  @override
  String get condition_report => 'Report condition';

  @override
  String get condition_reports => 'Reports';

  @override
  String get condition_last_days => 'Last 30 days';

  @override
  String get condition_none => 'No recent reports';

  @override
  String get condition_none_body =>
      'If you walked this trail recently, tell others how you found it.';

  @override
  String get condition_yours => 'Your report';

  @override
  String get condition_flag => 'Flag report';

  @override
  String get condition_flagged => 'Flagged';

  @override
  String get condition_flag_confirm =>
      'Flag reports that are false or offensive.';

  @override
  String get condition_flag_action => 'Flag';

  @override
  String get condition_question => 'How is the trail?';

  @override
  String get condition_note => 'Note (optional)';

  @override
  String get condition_note_hint => 'What did you find, and where?';

  @override
  String get condition_visibility =>
      'Your report is visible to other users for 30 days.';

  @override
  String get condition_publish => 'Publish report';

  @override
  String get condition_published => 'Report published.';

  @override
  String get condition_answer_sent => 'Thanks for your answer.';

  @override
  String get condition_offline =>
      'No connection. Reporting and answering need a connection.';

  @override
  String get condition_needs_connection => 'This needs an internet connection.';

  @override
  String get condition_load_failed => 'The reports could not be loaded.';

  @override
  String get condition_no_recent_walk =>
      'Only people who walked this trail in the last 7 days can report on it. If you are walking it now, finish the walk first.';

  @override
  String get condition_report_flagged =>
      'Your report on this trail was flagged. You cannot post a new one yet.';

  @override
  String get condition_own_report => 'You cannot answer your own report.';

  @override
  String get condition_already_voted =>
      'You have already answered this report.';

  @override
  String get condition_already_flagged =>
      'You have already flagged this report.';

  @override
  String get condition_gone => 'This report is no longer active.';

  @override
  String get condition_send_failed => 'It could not be sent. Try again.';

  @override
  String get achievements_title => 'Passport and points';

  @override
  String points_today(int earned, int cap) {
    return 'Today: $earned of $cap points';
  }

  @override
  String points_amount(int points) {
    return '+$points pts';
  }

  @override
  String get points_history_empty => 'No points yet';

  @override
  String get points_history_empty_body =>
      'Visit points of interest and complete trails to earn your first points.';

  @override
  String get points_history_error => 'The points history could not be loaded.';

  @override
  String get points_history_offline_empty =>
      'No connection and no saved points history.';

  @override
  String get points_load_more => 'Load more';

  @override
  String get points_load_more_failed =>
      'More entries could not be loaded. Try again.';

  @override
  String get points_kind_poi_first_visit =>
      'First visit to a point of interest';

  @override
  String get points_kind_trail_completion => 'Trail completed';

  @override
  String get points_kind_report_confirmed => 'Trail report confirmed';

  @override
  String get points_kind_other => 'Points earned';

  @override
  String get badges_title => 'Badges';

  @override
  String get badge_track_distance => 'Distance';

  @override
  String get badge_track_trails => 'Trails';

  @override
  String get badge_track_reports => 'Reporter';

  @override
  String get badge_tier_bronze => 'Bronze';

  @override
  String get badge_tier_silver => 'Silver';

  @override
  String get badge_tier_gold => 'Gold';

  @override
  String badge_progress_distance(String progress, int goal) {
    return '$progress / $goal km';
  }

  @override
  String badge_progress_count(int progress, int goal) {
    return '$progress / $goal';
  }

  @override
  String get badge_all_unlocked => 'All levels unlocked';

  @override
  String get badge_celebration_title => 'Badge unlocked';

  @override
  String get passport_title => 'Passport';

  @override
  String get passport_empty => 'No stamps yet';

  @override
  String get passport_empty_body =>
      'Complete a trail to earn your first stamp.';

  @override
  String passport_stamp_on(String date) {
    return 'Completed $date';
  }

  @override
  String get achievements_how_title => 'How to earn points';

  @override
  String achievements_how_body(int cap) {
    return 'Visit points of interest on a trail, complete trails and get your trail reports confirmed by other walkers. You can earn up to $cap points a day.';
  }

  @override
  String get achievements_rewards_note =>
      'Rewards from partners are in preparation.';

  @override
  String get achievements_error =>
      'Your passport and points could not be loaded.';

  @override
  String get achievements_offline_empty =>
      'No connection and nothing saved yet.';

  @override
  String get achievements_refresh_failed =>
      'Could not update. Showing saved data.';

  @override
  String get achievements_screen_title => 'Achievements';

  @override
  String get points_screen_title => 'Your points';

  @override
  String points_total(int points) {
    return '$points points';
  }

  @override
  String get points_see_history => 'See history ›';

  @override
  String get points_footer_note => 'Points are awarded after the walk is sent.';

  @override
  String badge_to_tier(String tier) {
    return 'to $tier';
  }

  @override
  String get badge_unit_trails => 'trails';

  @override
  String get badge_unit_reports => 'confirmed reports';

  @override
  String get badge_celebration_view => 'See achievements';

  @override
  String badge_celebration_line(String track, String tier, String text) {
    return '$track · $tier: $text';
  }

  @override
  String badge_achievement_distance(int goal) {
    return 'walked $goal km.';
  }

  @override
  String badge_achievement_trails(int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal trails',
      one: '1 trail',
    );
    return 'completed $_temp0.';
  }

  @override
  String badge_achievement_reports(int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal trail reports',
      one: '1 trail report',
    );
    return 'had $_temp0 confirmed.';
  }

  @override
  String get notifications_section => 'Alerts';

  @override
  String get notification_badges_title => 'Badge alerts';

  @override
  String get notification_badges_subtitle =>
      'Tell me when I unlock a badge while the app is closed';

  @override
  String get notification_weekly_title => 'Weekly summary';

  @override
  String get notification_weekly_subtitle =>
      'Mondays at 09:00, with last week\'s distance';

  @override
  String get notification_blocked =>
      'Notifications are turned off for this app.';

  @override
  String get notification_open_settings => 'Open settings';

  @override
  String get weekly_summary_notification_title => 'Your week on the trails';

  @override
  String weekly_summary_notification_body(String distance) {
    return 'You walked $distance last week. See your walks.';
  }
}
