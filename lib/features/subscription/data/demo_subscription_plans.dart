import '../domain/entities/subscription_plan.dart';

/// Static pricing used by the Sprint 1 pricing screen.
const List<SubscriptionPlan> demoSubscriptionPlans = <SubscriptionPlan>[
  SubscriptionPlan(
    id: 'free',
    name: 'Explorer',
    tagline: 'Sketch your first plot and get a feel for the planner.',
    monthlyPrice: 0,
    yearlyPrice: 0,
    maxProjects: 2,
    isCurrent: true,
    features: <String>[
      '2 land projects',
      'Plot dimensions + automatic area',
      '2D room layout',
      'Community support',
    ],
  ),
  SubscriptionPlan(
    id: 'pro',
    name: 'Architect',
    tagline: 'Everything you need for client-ready residential plans.',
    monthlyPrice: 19,
    yearlyPrice: 180,
    maxProjects: 25,
    isPopular: true,
    features: <String>[
      '25 land projects',
      'Map drawing + boundary import',
      '3D walkthrough previews',
      'Structural rule checks',
      'Export PDF & DXF',
      'Priority email support',
    ],
  ),
  SubscriptionPlan(
    id: 'studio',
    name: 'Studio',
    tagline: 'Built for teams shipping multiple builds per month.',
    monthlyPrice: 49,
    yearlyPrice: 468,
    maxProjects: 999,
    features: <String>[
      'Unlimited projects',
      'Team workspaces & roles',
      'AI layout suggestions (beta)',
      'Custom rule sets per region',
      'API + webhooks',
      'Dedicated success manager',
    ],
  ),
];
