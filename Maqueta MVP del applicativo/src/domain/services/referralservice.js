/**
 * ReferralService - Domain Service
 * Manages promotional referral code generation, reward calculations, and viral social sharing.
 */

class ReferralService {
  static DEFAULT_MEMBER_REWARD_DAYS = 15;
  static DEFAULT_FRIEND_DISCOUNT_PERCENT = 10;

  /**
   * Validate promotional code format
   * @param {string} code - e.g. "PORTALES-D1428"
   * @returns {boolean}
   */
  static isValidCode(code) {
    if (!code || typeof code !== 'string') return false;
    return /^PORTALES-[A-Z0-9]+$/i.test(code.trim());
  }

  /**
   * Build viral WhatsApp invitation text and deep link
   * @param {Object} params
   * @param {string} params.code - Referral code
   * @param {string} params.appHost - Current host URL (e.g. "192.168.18.33:3000")
   * @returns {string} WhatsApp web/api link
   */
  static generateWhatsAppShareUrl({ code = 'PORTALES-D1428', appHost = 'localhost:3000' }) {
    const rawHost = appHost.replace(/^https?:\/\//, '');
    const fullUrl = `http://${rawHost}/app`;
    const message = `¡Hola! Te invito a entrenar en Portales Gym Tacna. Usa mi código *${code}* para obtener Matrícula GRATIS y ${this.DEFAULT_FRIEND_DISCOUNT_PERCENT}% de descuento en tu plan: ${fullUrl}`;
    return `https://api.whatsapp.com/send?text=${encodeURIComponent(message)}`;
  }
}

module.exports = ReferralService;
