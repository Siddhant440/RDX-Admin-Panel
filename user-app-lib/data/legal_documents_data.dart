import 'package:flutter/material.dart';
import 'package:rdx_app/models/legal_document_model.dart';

/// Static legal content for the RDX user app.
///
/// Draft policies for an Indian food-ordering business.
/// Not certified legal advice. Items marked
/// “[To be confirmed by business]” must be reviewed before publication.
class LegalDocumentsData {
  LegalDocumentsData._();

  static const String contentVersion = '1.0';
  static const String lastReviewed = '15 November 2026';

  static const List<LegalDocumentModel> documents = [
    _terms,
    _privacy,
    _cancellationRefund,
    _delivery,
    _payment,
    _disclaimer,
    _contactLegal,
  ];

  static LegalDocumentModel? byId(String id) {
    for (final doc in documents) {
      if (doc.id == id) return doc;
    }
    return null;
  }

  // ── 1. Terms & Conditions ─────────────────────────────────────────────────
  static const _terms = LegalDocumentModel(
    id: 'terms',
    title: 'Terms & Conditions',
    subtitle: 'Rules for using the RDX app and placing orders',
    icon: Icons.description_outlined,
    lastUpdated: '15 November 2026',
    version: '1.0',
    sections: [
      LegalSection(
        title: '1. Acceptance of terms',
        body:
            'By downloading, installing, or using the RDX mobile application (“App”), you agree to these Terms & Conditions. If you do not agree, please do not use the App or place orders through it.\n\n'
            'These terms apply to customers in India who use RDX to browse the menu, place food orders, and manage their account. [To be confirmed by business: governing law and jurisdiction.]',
      ),
      LegalSection(
        title: '2. Account and eligibility',
        body:
            'You may need an account to place orders. You are responsible for keeping your login credentials secure and for all activity under your account.\n\n'
            'You must provide accurate contact and delivery information. You should be of legal age to enter into a contract in your state of residence. [To be confirmed by business: minimum age and any other eligibility rules.]',
      ),
      LegalSection(
        title: '3. Orders and acceptance',
        body:
            'Placing an order through the App is an offer to purchase. An order is confirmed only when we (or the restaurant) accept it and you receive a confirmation in the App or by notification.\n\n'
            'We may decline or cancel orders in cases of unavailability, pricing errors, suspected fraud, or operational constraints. You will be informed when that happens and, where payment was taken, refunds will be handled under our Cancellation & Refund Policy.',
      ),
      LegalSection(
        title: '4. Pricing and availability',
        body:
            'Menu items, prices, and offers shown in the App are subject to change and may vary by location or time. Prices are generally displayed inclusive or exclusive of applicable taxes as indicated in the checkout flow.\n\n'
            'Availability of items depends on kitchen capacity and stock. We do not guarantee that every listed item will always be available.',
      ),
      LegalSection(
        title: '5. Customer responsibilities',
        body: 'You agree to:\n'
            '• Provide a complete and accurate delivery address and contact number.\n'
            '• Be available to receive the order at the stated address within a reasonable time.\n'
            '• Not misuse the App, attempt to reverse-engineer it, or use it for unlawful purposes.\n'
            '• Not place orders that you do not intend to accept or pay for.',
      ),
      LegalSection(
        title: '6. Prohibited activities',
        body: 'You must not use the App to:\n'
            '• Engage in fraud, chargebacks without valid reason, or payment abuse.\n'
            '• Harass restaurant staff, delivery partners, or other users.\n'
            '• Scrape, copy, or redistribute menu data or content without permission.\n'
            '• Violate any applicable law.',
      ),
      LegalSection(
        title: '7. Service limitations',
        body:
            'RDX provides a platform to order food from participating kitchens. We do not manufacture the food ourselves unless stated otherwise. Service may be interrupted for maintenance, technical issues, or events beyond our control.\n\n'
            'Delivery times are estimates only. See our Delivery Policy for more detail.',
      ),
      LegalSection(
        title: '8. Changes to these terms',
        body:
            'We may update these Terms from time to time. The “Last updated” date at the top of this document will change when we do. Continued use of the App after changes means you accept the updated terms. Material changes may be communicated in the App or by other reasonable means.',
      ),
    ],
  );

  // ── 2. Privacy Policy ─────────────────────────────────────────────────────
  static const _privacy = LegalDocumentModel(
    id: 'privacy',
    title: 'Privacy Policy',
    subtitle: 'How we collect, use, and protect your information',
    icon: Icons.privacy_tip_outlined,
    lastUpdated: '15 November 2026',
    version: '1.0',
    sections: [
      LegalSection(
        title: '1. Introduction',
        body:
            'This Privacy Policy describes how RDX (“we”, “us”) collects, uses, stores, and shares personal information when you use the RDX App. We are committed to protecting your privacy in line with applicable Indian data protection principles.\n\n'
            '[To be confirmed by business: registered entity name and contact for privacy requests.]',
      ),
      LegalSection(
        title: '2. Information we collect',
        body: 'We may collect the following categories of information:\n\n'
            '• Account and contact: name, phone number, email address (when you provide them).\n'
            '• Delivery details: saved addresses, location labels, and related notes.\n'
            '• Order history: items ordered, order times, amounts, and status.\n'
            '• Payment-related data: payment method type and transaction status. We do not store full card numbers or UPI PINs on our servers; payments are processed by authorised payment partners.\n'
            '• Device and usage: app version, device type, and basic analytics to improve the service.\n'
            '• Support communications: messages you send when contacting support.',
      ),
      LegalSection(
        title: '3. How we use your information',
        body: 'We use your information to:\n'
            '• Create and manage your account.\n'
            '• Process and fulfil orders and communicate status updates.\n'
            '• Apply offers, coupons, and reward points where applicable.\n'
            '• Improve the App, menu recommendations, and customer experience.\n'
            '• Detect and prevent fraud or abuse.\n'
            '• Comply with legal obligations and respond to lawful requests.',
      ),
      LegalSection(
        title: '4. Third-party services',
        body:
            'We use trusted third-party services that may process data on our behalf, including:\n'
            '• Firebase (authentication, cloud functions, analytics, and related Google services).\n'
            '• Payment gateways and UPI / card processors for transactions.\n'
            '• Mapping or location helpers if used for delivery address selection.\n\n'
            'These providers process data under their own privacy terms and applicable law. We do not sell your personal information.',
      ),
      LegalSection(
        title: '5. Data security and retention',
        body:
            'We apply reasonable technical and organisational measures to protect personal data against unauthorised access, loss, or misuse. No method of transmission or storage is 100% secure.\n\n'
            'We retain account and order data for as long as needed to provide the service, meet legal and tax requirements, and resolve disputes. [To be confirmed by business: specific retention periods.]',
      ),
      LegalSection(
        title: '6. Your rights',
        body:
            'Subject to applicable law, you may request access to, correction of, or deletion of certain personal data we hold about you. You can update profile and address information in the App. For other privacy requests, use the Contact for Legal Queries option or in-app Support.\n\n'
            'You may also withdraw consent where processing is based on consent, without affecting the lawfulness of processing before withdrawal.',
      ),
      LegalSection(
        title: '7. Children’s privacy',
        body:
            'The App is not directed at children under the age of 18 (or the applicable age of majority). We do not knowingly collect personal information from children. If you believe we have done so, please contact us so we can take appropriate steps.',
      ),
      LegalSection(
        title: '8. Changes to this policy',
        body:
            'We may update this Privacy Policy periodically. The “Last updated” date will be revised when changes are made. Significant changes may be notified through the App.',
      ),
    ],
  );

  // ── 3. Cancellation & Refund Policy ───────────────────────────────────────
  static const _cancellationRefund = LegalDocumentModel(
    id: 'cancellation_refund',
    title: 'Cancellation & Refund Policy',
    subtitle: 'When you can cancel and how refunds are handled',
    icon: Icons.replay_outlined,
    lastUpdated: '15 November 2026',
    version: '1.0',
    sections: [
      LegalSection(
        title: '1. Overview',
        body:
            'This policy explains when orders can be cancelled and under what conditions refunds may be issued. Final decisions may depend on order status (e.g. whether preparation has started) and the specific circumstances of each case.',
      ),
      LegalSection(
        title: '2. Cancellation by the customer',
        body:
            'You may request cancellation of an order through the App or Support while the order is still in an early status (for example, Pending or before preparation has clearly started).\n\n'
            'Once the kitchen has started preparing your order, cancellation may not be possible. [To be confirmed by business: exact cut-off stages and any time windows.]',
      ),
      LegalSection(
        title: '3. Cancellation by RDX or the restaurant',
        body:
            'We or the restaurant may cancel an order due to item unavailability, kitchen capacity, delivery constraints, suspected fraud, or other operational reasons. You will be notified, and any amount already paid will be refunded according to this policy.',
      ),
      LegalSection(
        title: '4. Refund eligibility',
        body: 'Refunds may be considered in cases such as:\n'
            '• Order cancelled before preparation where payment was taken.\n'
            '• Confirmed non-delivery or significant failure attributable to us.\n'
            '• Incorrect or missing items that we verify and cannot reasonably remedy.\n'
            '• Failed payments where the amount was debited but the order was not created.\n\n'
            'Refunds are not typically issued solely because you changed your mind after the order entered preparation, or for delays that are within a reasonable range of the estimated time. [To be confirmed by business: specific refund criteria and any goodwill policies.]',
      ),
      LegalSection(
        title: '5. Refund processing',
        body:
            'Approved refunds are processed to the original payment method where possible. Processing time depends on the payment provider and your bank (often several working days).\n\n'
            'Reward points or coupons used on a cancelled order may be restored or adjusted according to our rewards and coupon rules. [To be confirmed by business: exact handling of points and coupons.]',
      ),
      LegalSection(
        title: '6. Incorrect or incomplete orders',
        body:
            'If you receive a wrong or incomplete order, please contact Support as soon as possible with your order ID and a clear description (and photos if helpful). We will review and offer a suitable resolution, which may include a replacement, partial credit, or refund where appropriate.',
      ),
      LegalSection(
        title: '7. How to request help',
        body:
            'Use in-app Support or the Contact for Legal Queries / Help Centre options. Provide your order ID and relevant details so we can assist you quickly.',
      ),
    ],
  );

  // ── 4. Delivery Policy ────────────────────────────────────────────────────
  static const _delivery = LegalDocumentModel(
    id: 'delivery',
    title: 'Delivery Policy',
    subtitle: 'How delivery works, charges, and what to expect',
    icon: Icons.delivery_dining_outlined,
    lastUpdated: '15 November 2026',
    version: '1.0',
    sections: [
      LegalSection(
        title: '1. Delivery area and address',
        body:
            'Delivery is available only in areas we currently service. You must provide a complete, accurate delivery address including landmark or building details where helpful.\n\n'
            'Incorrect or incomplete addresses may cause delays or failed delivery. Please keep your phone reachable around the expected delivery time.',
      ),
      LegalSection(
        title: '2. Delivery charges',
        body:
            'Delivery fees, if any, are shown at checkout before you confirm the order. Free delivery may apply above a certain order value or under specific promotions. Late-night or long-distance fees may apply as configured by the business.\n\n'
            '[To be confirmed by business: current fee structure and free-delivery thresholds.]',
      ),
      LegalSection(
        title: '3. Estimated delivery times',
        body:
            'The App may show estimated preparation and delivery times. These are indicative only and can change due to order volume, traffic, weather, or other factors.\n\n'
            'We aim to deliver within a reasonable time but do not guarantee exact arrival times.',
      ),
      LegalSection(
        title: '4. Delays and unforeseen circumstances',
        body:
            'Delays can occur due to peak hours, weather, traffic, or kitchen load. We will try to keep you informed through the App where possible. Extreme situations may lead to cancellation under our Cancellation & Refund Policy.',
      ),
      LegalSection(
        title: '5. Order handover',
        body:
            'Please be available to receive the order. If the delivery partner cannot reach you or complete the handover after reasonable attempts, the order may be marked as delivered or handled according to our operational rules, and refunds may not apply.\n\n'
            '[To be confirmed by business: contact attempts and no-show handling.]',
      ),
      LegalSection(
        title: '6. Incorrect delivery details',
        body:
            'If you notice a wrong address after placing the order, contact Support immediately. Changes may not always be possible once the order is out for delivery.',
      ),
    ],
  );

  // ── 5. Payment Policy ─────────────────────────────────────────────────────
  static const _payment = LegalDocumentModel(
    id: 'payment',
    title: 'Payment Policy',
    subtitle: 'Accepted methods, confirmation, and payment issues',
    icon: Icons.payments_outlined,
    lastUpdated: '15 November 2026',
    version: '1.0',
    sections: [
      LegalSection(
        title: '1. Accepted payment methods',
        body:
            'RDX may support one or more of the following, subject to availability and configuration:\n'
            '• UPI and UPI-based apps.\n'
            '• Cards (debit / credit) via authorised payment gateways.\n'
            '• Other online payment methods enabled in the App.\n'
            '• Cash on delivery, if enabled for your location and order type.\n\n'
            '[To be confirmed by business: which methods are live and any COD limits.]',
      ),
      LegalSection(
        title: '2. Payment confirmation',
        body:
            'For online payments, an order is typically confirmed after successful authorisation. You should receive an in-app confirmation. Keep the payment reference if you need support later.',
      ),
      LegalSection(
        title: '3. Failed and duplicate transactions',
        body:
            'If a payment fails, the order may not be created. If an amount was debited but the order was not confirmed, the amount is usually reversed by the payment provider within a few working days. Contact Support with your payment reference if the issue persists.\n\n'
            'In rare cases of duplicate charges, we will investigate and arrange a refund of the extra amount once verified.',
      ),
      LegalSection(
        title: '4. Pricing and taxes',
        body:
            'The payable amount at checkout includes item totals, applicable discounts, delivery fees, and taxes (such as GST) as shown. The final amount charged is the one confirmed at the time of successful payment and order creation.',
      ),
      LegalSection(
        title: '5. Payment disputes',
        body:
            'For disputes about charges, first contact in-app Support with your order ID and payment details. Raising a chargeback without first seeking resolution with us may delay investigation. We will cooperate with payment partners as required.',
      ),
      LegalSection(
        title: '6. Security',
        body:
            'Payments are processed through secure, authorised gateways. RDX does not store full card numbers or sensitive authentication data on its own servers.',
      ),
    ],
  );

  // ── 6. Disclaimer ─────────────────────────────────────────────────────────
  static const _disclaimer = LegalDocumentModel(
    id: 'disclaimer',
    title: 'Disclaimer',
    subtitle: 'Important limitations of our service and information',
    icon: Icons.info_outline,
    lastUpdated: '15 November 2026',
    version: '1.0',
    sections: [
      LegalSection(
        title: '1. Menu and availability',
        body:
            'Menu items, descriptions, and availability are provided for information and ordering convenience. Actual availability depends on kitchen capacity and stock. We reserve the right to modify the menu without prior notice.',
      ),
      LegalSection(
        title: '2. Food images and presentation',
        body:
            'Photographs and images in the App are illustrative. Actual presentation, portion size, and garnish may differ. Images do not constitute a warranty of exact appearance.',
      ),
      LegalSection(
        title: '3. Pricing',
        body:
            'Prices may change. In case of obvious pricing errors, we may cancel the order and refund any amount paid. We are not obliged to fulfil orders at an incorrect price that is clearly a mistake.',
      ),
      LegalSection(
        title: '4. Service interruptions',
        body:
            'The App and related services may be unavailable at times due to maintenance, technical issues, or events beyond our reasonable control. We are not liable for any resulting inconvenience to the extent permitted by law.',
      ),
      LegalSection(
        title: '5. Delivery estimates',
        body:
            'Any estimated delivery or preparation times are approximate. We do not guarantee exact arrival times.',
      ),
      LegalSection(
        title: '6. Third-party services',
        body:
            'The App may rely on third-party services (payments, maps, cloud infrastructure). We are not responsible for outages or failures of those third parties beyond our control.',
      ),
      LegalSection(
        title: '7. General',
        body:
            'Nothing in these documents excludes or limits liability that cannot be excluded or limited under applicable Indian law. These policies are provided for transparency and operational clarity and should be read together with the Terms & Conditions.',
      ),
    ],
  );

  // ── 7. Contact for Legal Queries ──────────────────────────────────────────
  static const _contactLegal = LegalDocumentModel(
    id: 'contact_legal',
    title: 'Contact for Legal Queries',
    subtitle: 'How to reach us about policies and legal questions',
    icon: Icons.mail_outline,
    lastUpdated: '15 November 2026',
    version: '1.0',
    sections: [
      LegalSection(
        title: '1. How to raise a legal or policy question',
        body:
            'If you have a question about our Terms, Privacy Policy, refunds, delivery, or other legal/policy topics, you can:\n\n'
            '• Use the in-app Support / Help Centre from your profile or settings.\n'
            '• Open the relevant policy document and use “Contact Support” where available.\n\n'
            'Please include your registered phone or email, order ID (if relevant), and a clear description of your question so we can respond appropriately.',
      ),
      LegalSection(
        title: '2. Support channels',
        body:
            'Primary channel: in-app Help Centre / Support (recommended for order-related and account issues).\n\n'
            '[To be confirmed by business: official support email, phone number, and postal address if any. Do not invent contact details.]',
      ),
      LegalSection(
        title: '3. Privacy-related requests',
        body:
            'For access, correction, or deletion requests regarding your personal data, use Support and mark your request as privacy-related, or follow any dedicated privacy contact published by the business after legal review.',
      ),
      LegalSection(
        title: '4. Response times',
        body:
            'We aim to acknowledge support and policy queries within a reasonable time. Complex legal or data requests may take longer. [To be confirmed by business: target response SLAs.]',
      ),
      LegalSection(
        title: '5. Important note',
        body:
            'The policies in this Legal section are draft operational documents. They are not a substitute for professional legal advice. Final wording and any binding commitments must be approved by the business owner and, where appropriate, legal counsel before being relied upon as formal terms.',
      ),
    ],
  );
}
