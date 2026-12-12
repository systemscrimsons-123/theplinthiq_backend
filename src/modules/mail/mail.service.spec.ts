import { describe, expect, it, jest } from '@jest/globals';
import { MailService } from './mail.service';

jest.mock('nodemailer', () => ({
  createTransport: jest.fn(() => ({
    sendMail: jest.fn(async () => ({ messageId: 'msg-1', accepted: [], rejected: [] })),
  })),
}));

describe('MailService email links', () => {
  const makeService = (env: Record<string, string | undefined>) => {
    const config = {
      get: jest.fn((key: string, defaultValue?: any) =>
        env[key] !== undefined ? env[key] : defaultValue,
      ),
    };
    const service = new MailService(config as any);
    const sendMailSpy = jest
      .spyOn(service, 'sendMail')
      .mockResolvedValue({ success: true, messageId: 'msg-1' });
    return { service, sendMailSpy };
  };

  it('uses https://theplinthiq.com for verification and reset links in production when FRONTEND_URL is unset', async () => {
    const { service, sendMailSpy } = makeService({ NODE_ENV: 'production' });

    await service.sendVerificationEmail('artist@example.com', 'Artist', 'tok-verify');
    expect(sendMailSpy).toHaveBeenCalledWith(
      expect.objectContaining({
        text: expect.stringContaining('https://theplinthiq.com/verify-email?token=tok-verify'),
        html: expect.stringContaining('https://theplinthiq.com/verify-email?token=tok-verify'),
      }),
    );

    sendMailSpy.mockClear();

    await service.sendPasswordResetEmail('artist@example.com', 'Artist', 'tok-reset');
    expect(sendMailSpy).toHaveBeenCalledWith(
      expect.objectContaining({
        text: expect.stringContaining('https://theplinthiq.com/reset-password?token=tok-reset'),
        html: expect.stringContaining('https://theplinthiq.com/reset-password?token=tok-reset'),
      }),
    );
  });

  it('strips trailing slashes from explicit FRONTEND_URL', async () => {
    const { service, sendMailSpy } = makeService({
      NODE_ENV: 'production',
      FRONTEND_URL: 'https://custom.theplinthiq.com/',
    });

    await service.sendVerificationEmail('artist@example.com', 'Artist', 'tok-123');
    expect(sendMailSpy).toHaveBeenCalledWith(
      expect.objectContaining({
        text: expect.stringContaining(
          'https://custom.theplinthiq.com/verify-email?token=tok-123',
        ),
      }),
    );
  });
});
