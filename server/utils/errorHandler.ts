// Request fields that help debugging without identifying a player. Never add interactiveNonce,
// displayName, username or profileId here.
const LOGGED_REQUEST_FIELDS = ["urlSlug", "assetId", "uniqueName", "sceneDropId", "webhookType"];

const pickLoggedFields = (source: any) => {
  const fields: Record<string, unknown> = {};
  if (!source || typeof source !== "object") return fields;
  for (const key of LOGGED_REQUEST_FIELDS) if (source[key] !== undefined) fields[key] = source[key];
  return fields;
};

const truncate = (text: string) => (text.length > 300 ? `${text.slice(0, 300)}...` : text);

// One-line summary of a thrown value. SDK errors carry the API's message in `message` and the raw
// response (possibly a whole HTML page) in `data`, which is never logged.
export const summarizeError = (error: any) => {
  if (typeof error === "string") return { message: truncate(error) };
  if (!error || typeof error !== "object") return { message: String(error) };

  let message = error.data?.errors?.[0]?.message ?? error.message;
  if (typeof message !== "string") message = message === undefined ? undefined : JSON.stringify(message);
  if (message && /<\s*(html|!doctype|h1|head|body)/i.test(message)) message = "HTML response";

  return {
    name: error.name,
    status: error.status ?? error.response?.status,
    sdkMethod: error.sdkMethod,
    message: message ? truncate(message) : undefined,
  };
};

export const errorHandler = ({
  error,
  functionName,
  message,
  req,
  res,
}: {
  error: any;
  functionName: string;
  message: string;
  req?: any;
  res?: any;
}) => {
  try {
    if (process.env.NODE_ENV === "development") console.error("ERROR:", error);

    console.error(
      JSON.stringify({
        errorContext: {
          message,
          functionName,
        },
        requestContext: {
          requestId: req?.id,
          ...pickLoggedFields(req?.query),
          ...pickLoggedFields(req?.body),
        },
        error: summarizeError(error),
      }),
    );

    if (res && !res.headersSent) return res.status(error.status || 500).send({ error, message, success: false });
    return { error };
  } catch (e) {
    console.error("ERROR printing the logs", summarizeError(e).message);
    if (res && !res.headersSent) return res.status(500).send({ error: e, message, success: false });
    return { error: e };
  }
};
