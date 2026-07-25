import { ModelType } from '../types';

const KIE_API_BASE = import.meta.env.DEV ? '/kie-api/api/v1/jobs' : 'https://api.kie.ai/api/v1/jobs';

export interface CreateTaskPayload {
  model: string;
  input: {
    prompt: string;
    image_url?: string;
    aspect_ratio?: string;
  };
  callBackUrl?: string;
}

export interface TaskResponse {
  code: number;
  message: string;
  data?: {
    taskId: string;
    recordId?: string;
  };
}

export interface TaskStatusResponse {
  code: number;
  message: string;
  data?: {
    taskId: string;
    status: 'pending' | 'processing' | 'success' | 'failed';
    resultUrl?: string;
    failReason?: string;
    output?: {
      image_url?: string;
      images?: string[];
    };
  };
}

export class KieService {
  private apiKey: string;

  constructor(apiKey?: string) {
    this.apiKey = apiKey || import.meta.env.VITE_KIE_API_KEY || localStorage.getItem('KIE_API_KEY') || '';
  }

  public setApiKey(key: string) {
    this.apiKey = key;
    localStorage.setItem('KIE_API_KEY', key);
  }

  public getApiKey(): string {
    return this.apiKey;
  }

  /**
   * Generates image using selected model via Kie.ai
   */
  async generateImage(
    model: ModelType,
    prompt: string,
    onProgress?: (statusText: string) => void
  ): Promise<string> {
    if (!this.apiKey) {
      throw new Error('KIE_API_KEY_MISSING');
    }

    onProgress?.('Initializing generation request with Kie.ai...');

    // Model identifier mapping for Kie.ai Market
    const modelIdentifier = model === 'google/nano-banana-2-lite' 
      ? 'nano-banana-2-lite' 
      : 'z-image';

    const payload: CreateTaskPayload = {
      model: modelIdentifier,
      input: {
        prompt,
        aspect_ratio: '1:1',
      },
    };

    console.log('Sending task creation request to Kie.ai:', payload);

    const response = await fetch(`${KIE_API_BASE}/createTask`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${this.apiKey}`,
      },
      body: JSON.stringify(payload),
    });

    const responseText = await response.text();
    let data: any = {};
    try {
      data = JSON.parse(responseText);
      console.log('Kie.ai API Response:', data);
    } catch {
      console.error('Non-JSON response from Kie.ai:', responseText);
    }

    if (!response.ok) {
      const errMsg = data.msg || data.message || data.error || responseText;
      throw new Error(`Kie.ai API Error (${response.status}): ${errMsg}`);
    }

    // Check code or status in JSON body
    if (data.code !== undefined && data.code !== 200 && data.code !== 0) {
      const errMsg = data.msg || data.message || data.error || `Response code ${data.code}`;
      throw new Error(`Kie.ai Task Creation Failed: ${errMsg}`);
    }

    const taskId = data.data?.taskId || data.data?.recordId || data.taskId || data.recordId;
    if (!taskId) {
      const errMsg = data.msg || data.message || 'No task ID or record ID returned from Kie.ai API';
      throw new Error(errMsg);
    }

    // Poll for status
    return this.pollTaskStatus(taskId, onProgress);
  }

  private async pollTaskStatus(
    taskId: string,
    onProgress?: (statusText: string) => void
  ): Promise<string> {
    const maxAttempts = 60; // 60 attempts * 2s = 120s max
    let attempt = 0;

    while (attempt < maxAttempts) {
      attempt++;
      onProgress?.(`Generating image... (${attempt * 2}s)`);

      await new Promise((resolve) => setTimeout(resolve, 2000));

      const response = await fetch(`${KIE_API_BASE}/recordInfo?taskId=${taskId}`, {
        method: 'GET',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${this.apiKey}`,
        },
      });

      if (!response.ok) {
        continue;
      }

      const responseText = await response.text();
      let statusData: any = {};
      try {
        statusData = JSON.parse(responseText);
      } catch {
        continue;
      }

      const state = statusData.data?.state || statusData.data?.status || statusData.state || statusData.status;

      if (state === 'success' || state === 'SUCCESS' || state === 'COMPLETED') {
        let imageUrl = statusData.data?.resultUrl;

        if (!imageUrl && statusData.data?.resultJson) {
          try {
            const parsedResult = typeof statusData.data.resultJson === 'string'
              ? JSON.parse(statusData.data.resultJson)
              : statusData.data.resultJson;
            imageUrl = parsedResult.resultUrls?.[0] || parsedResult.url || parsedResult.image;
          } catch (e) {
            console.error('Failed to parse resultJson:', e);
          }
        }

        if (!imageUrl) {
          imageUrl =
            statusData.data?.output?.image_url ||
            statusData.data?.output?.images?.[0] ||
            statusData.resultUrl;
        }

        if (!imageUrl) {
          throw new Error('Task succeeded on Kie.ai but no image URL was found in response.');
        }

        return imageUrl;
      } else if (state === 'fail' || state === 'failed' || state === 'FAILED') {
        const failMsg =
          statusData.data?.failMsg ||
          statusData.data?.failReason ||
          statusData.msg ||
          'Image generation failed on Kie.ai';
        throw new Error(failMsg);
      }
    }

    throw new Error('Generation timed out. Please try again.');
  }
}

export const kieService = new KieService();
