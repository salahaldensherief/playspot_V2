import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';

import 'widgets/profile_logout_listener.dart';
import 'widgets/logout_button.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_menu_section.dart';
import 'widgets/referral_card.dart';
import 'widgets/loyalty_level_card.dart';
import 'widgets/theme_mode_selector.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ProfileLogoutListener(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: 20.allPadding,
            child: Column(
              children: [
                const ThemeModeSelector(),
                12.verticalSpace,
                const ProfileHeader(),
                12.verticalSpace,
                const LoyaltyLevelCard(),
                12.verticalSpace,
                const ReferralCard(),
                24.verticalSpace,
                const ProfileMenuSection(),
                30.verticalSpace,
                const LogoutButton(),
                const SafeBottomSpacer(extraPadding: 150, androidOnly: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
